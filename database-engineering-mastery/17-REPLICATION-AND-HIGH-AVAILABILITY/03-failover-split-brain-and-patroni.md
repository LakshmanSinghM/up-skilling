# 03. High Availability, Split-Brain Elimination & Patroni Architecture

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain the mechanics of **Automatic Failover** and the conditions required for replica promotion.
- Analyze the catastrophic consequences of **Split-Brain** during network partitions.
- Deploy and configure **Patroni with etcd** to guarantee zero-split-brain PostgreSQL high availability.
- Implement node fencing mechanisms (STONITH / API fencing).

---

## 2. The Split-Brain Catastrophe Explained

A Split-Brain occurs when a network partition creates two independent "leaders" accepting writes simultaneously:

```mermaid
flowchart TD
    subgraph DC1["Data Center 1 (Isolated by Fiber Cut!)"]
        OldMaster["Node 1: Old Primary\n(Still alive, accepts writes from DC1 clients!)"]
    end

    subgraph DC2["Data Center 2"]
        NewMaster["Node 2: Standby\n(Misses heartbeats -> Promotes itself to Primary!\nAccepts writes from DC2 clients!)"]
    end

    OldMaster <-.->|Network Partition (Severed Connection)| NewMaster
    OldMaster --> DivergedWAL1[("WAL Fork A (e.g. Account balance = $500)")]
    NewMaster --> DivergedWAL2[("WAL Fork B (e.g. Account balance = $800)")]
```

When the network partition heals:
- Both nodes have diverged transaction logs.
- Transactions cannot be merged automatically.
- The business suffers permanent data corruption and manual database surgical repair!

---

## 3. The Solution: Patroni + etcd Distributed Consensus

To eliminate split-brain, PostgreSQL clusters rely on **Patroni** (an orchestration daemon running alongside each PostgreSQL instance) backed by a 3-node **etcd** cluster (Raft consensus):

```mermaid
flowchart TD
    subgraph etcdCluster["etcd Distributed Consensus Cluster (Raft Quorum: 3 Nodes)"]
        etcd["Leader Key: /service/batman/leader\nValue: 'node-1' (TTL: 10 seconds)"]
    end

    subgraph Node1["Database Node 1 (Primary)"]
        P1["Patroni Daemon"] <--> PG1[("PostgreSQL 16 Primary")]
        P1 -->|"Heartbeat renews leader lease every 10s"| etcd
    end

    subgraph Node2["Database Node 2 (Standby)"]
        P2["Patroni Daemon"] <--> PG2[("PostgreSQL 16 Standby")]
        P2 -->|"Watches leader key"| etcd
    end

    subgraph Node3["Database Node 3 (Standby)"]
        P3["Patroni Daemon"] <--> PG3[("PostgreSQL 16 Standby")]
        P3 -->|"Watches leader key"| etcd
    end
```

### The Failover Lifecycle with Patroni:
1. **Heartbeat Failure**: If Node 1 experiences a hardware crash or network partition, it fails to renew its etcd lease within the 10-second TTL.
2. **Lease Expiration**: etcd deletes the `/service/batman/leader` key.
3. **Candidate Selection**: Patroni instances on Node 2 and Node 3 inspect their local `replay_lsn`. The node with the **most recent WAL location** puts forward its candidacy.
4. **Leader Election**: Candidate node writes its name to the empty `/service/batman/leader` key in etcd.
5. **Promotion**: Once etcd confirms the lease write, Patroni issues:
   ```sql
   SELECT pg_promote();
   ```
   Node 2 becomes the new Primary.
6. **Automatic Demotion & Fencing**: If Node 1 ever comes back online, its local Patroni daemon reads etcd, sees that Node 2 owns the lease, immediately **shuts down Node 1**, re-configures it as a Standby via `pg_rewind`, and connects it to Node 2! Split-brain is mathematically prevented.

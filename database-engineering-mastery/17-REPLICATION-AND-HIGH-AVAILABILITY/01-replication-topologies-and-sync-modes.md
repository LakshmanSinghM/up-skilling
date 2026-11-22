# 01. Replication Models, Topologies & Synchronization Modes

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Compare the three fundamental synchronization modes: **Asynchronous**, **Synchronous**, and **Semi-Synchronous**.
- Trace the flow of WAL/Binlog bytes from the primary write-ahead log to standby buffer pools.
- Evaluate replication topologies: Single-Primary Multi-Replica, Cascading Replication, and Multi-Primary.
- Analyze the latency and durability trade-offs using mathematical probability of data loss ($RPO$).

---

## 2. Replication Synchronization Modes Compared

```mermaid
flowchart TD
    subgraph Async["1. Asynchronous Replication (Default)"]
        A_Pri["Primary: Writes to WAL & Commits immediately!"]
        A_Pri -.->|"Streams WAL in background"| A_Rep["Replica: Replays WAL"]
        A_Pri --> A_Pros["Throughput: Maximum (Lowest Latency).\nRPO > 0 (Risk of data loss on primary crash)."]
    end

    subgraph Sync["2. Synchronous Replication"]
        S_Pri["Primary: Writes WAL -> Sends to Replica"]
        S_Pri --> S_Wait["Blocks Commit until Replica fsyncs!"]
        S_Wait --> S_Rep["Replica: Confirms fsync to Primary"]
        S_Wait --> S_Pros["RPO = 0 (Zero data loss).\nLatency: High (Tied to network RTT & slowest replica)."]
    end

    subgraph SemiSync["3. Semi-Synchronous Replication (Enterprise Standard)"]
        SS_Pri["Primary: Waits for AT LEAST ONE replica ACK before commit!"]
        SS_Pri --> SS_Pros["RPO ~ 0 without waiting for all replicas.\nFalls back to async if replicas fail."]
    end
```

---

## 3. Replication Topologies

### A. Single-Primary with Read Replicas (Standard OLTP)
- 1 Primary node handles 100% of writes (`INSERT`, `UPDATE`, `DELETE`).
- 2 to 5 Read Replicas handle read traffic (`SELECT`).
- *Limitation*: As read replicas multiply (e.g. 10 replicas), the primary spends significant CPU and network egress bandwidth streaming WAL/Binlog to all 10 replicas simultaneously.

### B. Cascading Replication (Scaling Beyond 10 Replicas)
To scale read traffic across hundreds of replicas without overloading the primary:
- The Primary streams WAL to **Intermediate Standby 1**.
- Intermediate Standby 1 re-streams the WAL downstream to 10 leaf read replicas!

```mermaid
flowchart TD
    Primary[("Primary Database (Port 5432)")] --> Standby1[("Intermediate Standby 1")]
    Primary --> Standby2[("Intermediate Standby 2")]
    
    Standby1 --> R1[("Read Replica 1A")]
    Standby1 --> R2[("Read Replica 1B")]
    Standby1 --> R3[("Read Replica 1C")]

    Standby2 --> R4[("Read Replica 2A")]
    Standby2 --> R5[("Read Replica 2B")]
```

---

## 4. Multi-Primary (Active-Active) Replication: The Split-Brain Danger
Some teams attempt Multi-Primary replication (accepting writes on Node A and Node B concurrently):
- **The Inherent Conflict**:
  - Node A updates row 1: `balance = 500`.
  - Node B updates row 1 concurrently: `balance = 600`.
- Because nodes are separated by network latency, both commit locally!
- When replication events cross paths in the network, the database enters **Split-Brain** or data divergence.
- *Relational Law*: Pure Active-Active multi-primary is mathematically impossible with single-master ACID RDBMS without distributed consensus (Raft/Paxos) or CRDTs. Always use single-primary architectures or Distributed SQL (CockroachDB/Spanner).

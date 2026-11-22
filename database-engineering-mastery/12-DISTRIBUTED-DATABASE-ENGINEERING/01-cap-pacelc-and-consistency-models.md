# 01. CAP Theorem, PACELC & Distributed Consistency Models

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Formulate the physical reality of the **CAP Theorem** and explain why "CA" systems cannot exist in networked environments.
- Apply the **PACELC Theorem** to evaluate database behavior during normal operation and network partitions.
- Differentiate between **Linearizability**, **Sequential Consistency**, **Causal Consistency**, and **Eventual Consistency**.
- Classify modern databases (CockroachDB, Spanner, Cassandra, DynamoDB, MongoDB) along the consistency spectrum.

---

## 2. CAP Theorem: The Inevitability of Partition Tolerance

Formulated by Eric Brewer and formally proven by Gilbert & Lynch, the CAP theorem states that a distributed data store can guarantee at most two of three properties:

```mermaid
flowchart TD
    subgraph CAP["CAP Theorem"]
        C["Consistency (Linearizability)\nEvery read receives the most recent write or an error."]
        A["Availability\nEvery non-failing node returns a non-error response (without guarantee of latest data)."]
        P["Partition Tolerance\nThe system continues to function despite arbitrary network packet drops / splits."]
    end

    C --- CP["CP: Consistency + Partition Tolerance\n(Spanner, CockroachDB, HBase)\nRejects writes if quorum unreachable."]
    A --- AP["AP: Availability + Partition Tolerance\n(Cassandra, DynamoDB, CouchDB)\nAccepts writes on both sides of partition; reconciles later."]
    P --- CA["CA: (A Myth on Networks!)\nTraditional single-node RDBMS (Single Postgres/MySQL node)."]
```

> [!IMPORTANT]
> **The Fallacy of "Choosing CA":**
> In distributed systems, **Network Partitions ($P$) are a physical law of networking** (fiber cuts, router reboots, cloud VPC latency spikes). You **cannot choose "CA"**. When a network partition occurs, your distributed database must choose either:
> 1. **Consistency ($CP$)**: Reject writes on the minority side of the partition to prevent stale or conflicting data.
> 2. **Availability ($AP$)**: Accept writes on both partitioned sides, leading to data divergence (Split-Brain) that must be reconciled later.

---

## 3. The PACELC Theorem: Evaluating Normal Operation

Daniel Abadi recognized that the CAP theorem only describes behavior **during rare network partitions**. What happens $99.99\%$ of the time when the network is healthy?

**The PACELC Rule**:
$$\text{If } \mathbf{P} \text{artition} \rightarrow \text{choose } \mathbf{A} \text{ or } \mathbf{C}; \quad \mathbf{E} \text{lse} \rightarrow \text{choose } \mathbf{L} \text{atency or } \mathbf{C} \text{onsistency}$$

```mermaid
flowchart TD
    Decision{"Is there a Network Partition?"}
    
    Decision -- YES (P) --> P_Choice{"Choose between:"}
    P_Choice -- Availability (A) --> PA["AP System"]
    P_Choice -- Consistency (C) --> PC["CP System"]
    
    Decision -- NO (E - Else) --> E_Choice{"Choose between:"}
    E_Choice -- Low Latency (L) --> EL["EL System (Asynchronous replication)"]
    E_Choice -- Strong Consistency (C) --> EC["EC System (Synchronous quorum replication)"]
```

### Database Classification under PACELC:

| Database | PACELC Classification | Physical Behavior |
| :--- | :---: | :--- |
| **CockroachDB / Spanner** | **PC / EC** | During partitions, preserves consistency ($PC$). Under normal operation, replicates via Raft/Paxos before acknowledging client, choosing consistency over latency ($EC$). |
| **Apache Cassandra / DynamoDB** | **PA / EL** | During partitions, accepts writes on any node ($PA$). Under normal operation, acknowledges writes locally and replicates asynchronously for sub-10ms latency ($EL$). |
| **MongoDB** | **PC / EC** (with `w: "majority"`) | Strict Raft-like election; minority partition stops accepting writes ($PC$). |

---

## 4. The Data Consistency Spectrum

Distributed consistency is not a binary choice between "Strong" and "Eventual":

```mermaid
flowchart LR
    Strict["Strict Serializability\n(Global Wall-Clock Order)"] --> Lin["Linearizability\n(Single-operation, real-time order)"]
    Lin --> Seq["Sequential Consistency\n(Program order preserved, wall-clock relaxed)"]
    Seq --> Causal["Causal Consistency\n(Cause precedes effect)"]
    Causal --> ReadAfterWrite["Read-Your-Own-Writes\n(User sees their own edits)"]
    ReadAfterWrite --> Eventual["Eventual Consistency\n(Replicas converge given enough time)"]
```

1. **Linearizability (Strong Consistency)**:
   - If Client A writes value $V_2$ and receives acknowledgment at time $T_1$, any client reading after $T_1$ is mathematically guaranteed to read $V_2$ or a newer value.
2. **Sequential Consistency**:
   - Operations take effect in some sequential order, and operations of each individual process appear in this sequence in the order specified by its program.
3. **Causal Consistency**:
   - Operations related by causality (e.g., a question followed by an answer) are seen by all nodes in the same order. Concurrent unrelated writes can be seen in different orders.
4. **Eventual Consistency**:
   - If no further mutations occur, all replicas will eventually converge to the same value. Readers may read stale data indefinitely while replication is in flight.

---

## 5. Summary & Key Takeaways
1. A network partition forces a choice between Consistency ($CP$) and Availability ($AP$).
2. The PACELC theorem captures the daily trade-off between Latency ($L$) and Consistency ($C$) during normal operations.
3. Financial ledgers and inventory reservations require **PC/EC** (CockroachDB, Spanner, or synchronous RDBMS).
4. Social feeds, chat notifications, and metric telemetry thrive on **PA/EL** (Cassandra, DynamoDB).

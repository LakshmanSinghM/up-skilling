# 01. Distributed SQL Architecture: Spanner, CockroachDB & YugabyteDB

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Deconstruct the two-tier architecture of **Distributed SQL**: Stateless SQL Query Layer + Stateful Distributed Key-Value Storage.
- Explain **Multi-Raft Range Grouping** where individual 64MB data ranges form independent consensus groups.
- Compare the architectural implementations of **Google Cloud Spanner**, **CockroachDB**, and **YugabyteDB**.
- Determine the operational inflection point for migrating from PostgreSQL to Distributed SQL.

---

## 2. Distributed SQL: The Best of Both Worlds

For decades, software engineers were forced into a trade-off:
- **Traditional RDBMS (Postgres/MySQL)**: Full ACID, relational schemas, expressive SQL, but **strictly single-node writes**.
- **NoSQL (Cassandra/DynamoDB)**: Horizontal multi-node scale, high write throughput, but **no ACID joins, weak consistency, and primitive APIs**.

**Distributed SQL** solves this by unifying a standard relational SQL interface with an auto-sharding, Raft/Paxos-replicated storage engine:

```mermaid
flowchart TD
    Client["Client Applications (Spring Boot JDBC / pgjdbc)"] --> SQL_Layer["Stateless SQL Execution Layer\n(Parses SQL, builds distributed query plan)"]
    
    subgraph StorageLayer["Distributed Key-Value Engine (Multi-Raft)"]
        Range1["Range 1: [Keys 000..099]\nRaft Group 1 (3 Replicas across Node A, B, C)"]
        Range2["Range 2: [Keys 100..199]\nRaft Group 2 (3 Replicas across Node B, C, D)"]
        Range3["Range 3: [Keys 200..299]\nRaft Group 3 (3 Replicas across Node A, C, D)"]
    end

    SQL_Layer --> StorageLayer
```

---

## 3. Multi-Raft Range Grouping

Rather than running a single massive Raft consensus group across the entire multi-terabyte database (which would create a massive leader bottleneck):
1. The table keyspace is sliced into small contiguous chunks called **Ranges** (typically **64 MB** in CockroachDB and YugabyteDB).
2. Each 64MB range runs its **own independent Raft consensus group** consisting of 3 or 5 replicas spread across different physical nodes or availability zones.
3. If Range 1 is receiving heavy writes, its Raft leader processes commits without affecting Range 2 or Range 3!
4. **Range Splits**: When a range grows beyond 64 MB, the engine splits it into two 32 MB ranges and rebalances replicas across the cluster automatically with zero downtime.

---

## 4. Architectural Comparison: Spanner vs. CockroachDB vs. YugabyteDB

| Architectural Dimension | Google Cloud Spanner | CockroachDB | YugabyteDB |
| :--- | :--- | :--- | :--- |
| **Consensus Protocol** | Paxos | Raft (Multi-Raft) | Raft (Multi-Raft) |
| **Clock Synchronization** | **TrueTime** (Hardware Atomic Clocks + GPS) | **Hybrid Logical Clocks (HLC)** | **Hybrid Logical Clocks (HLC)** |
| **SQL Engine** | Proprietary Google SQL / PostgreSQL dialect | Custom Go-based PostgreSQL dialect | **PostgreSQL Core Fork (YSQL)** (Full extension support) |
| **Storage Engine** | Colossus (Distributed File System) | Pebble (LSM-tree in Go) | DocDB (Custom C++ RocksDB fork) |
| **Infrastructure Lock-In**| Google Cloud Platform only | Cloud-Agnostic (AWS, GCP, Bare Metal) | Cloud-Agnostic (AWS, GCP, Bare Metal) |

---

## 5. When to Migrate to Distributed SQL
Migrate to Distributed SQL **only when**:
1. Your write volume exceeds single-master capacity ($> 15,000 \text{ write TPS}$) and manual application sharding is unacceptable.
2. You require **Multi-Region Active-Active ACID compliance** with strict data residency laws (GDPR user rows pinned to European nodes).
3. *Warning*: Single-row point lookups in Distributed SQL have higher baseline latency ($2\text{ms} - 5\text{ms}$) than single-node PostgreSQL ($0.2\text{ms}$) due to Raft network quorum consensus hops.

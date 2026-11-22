# Technology Comparison: Relational, NoSQL & Distributed SQL Platforms

This document provides a rigorous, point-by-point comparative matrix evaluating the dominant database platforms used in enterprise backends.

---

## 📊 Comprehensive Architectural Comparison Matrix

| Architectural Dimension | PostgreSQL (16+) | MySQL (8.4 LTS / 8.0) | CockroachDB / YugabyteDB | Apache Cassandra | Amazon DynamoDB | ClickHouse |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Primary Category** | Relational / Object-Relational (RDBMS) | Relational (RDBMS) | Distributed SQL (NewSQL) | Distributed Wide-Column NoSQL | Managed Cloud Key-Value / Document | Columnar Analytical (OLAP) |
| **Data Storage Model** | Heap Files + B+Tree Secondary Indexes | Clustered Index (B+Tree PK) + Secondary B+Trees | Distributed Key-Value (Pebble/RocksDB) with Raft | Log-Structured Merge-tree (LSM-Tree) | Distributed Partitioned B-Tree / SSD | Columnar Chunked & Vectorized MergeTree |
| **Transaction ACID Scope**| Full ACID across single node / database | Full ACID across single node / database | Full ACID globally across distributed nodes | Tunable Eventual Consistency (Row-level only) | ACID across single row (Optional multi-item ACID) | Non-ACID / Asynchronous batch mutations |
| **Concurrency Control**| Multi-Version Concurrency Control (MVCC) with tuple append | MVCC via Undo Log rollback segments | Multi-Version Concurrency Control (MVCC) + Distributed Locks | Timestamp-based Last-Write-Wins (LWW) | Optimistic Concurrency Control via Version attributes | Partition append-only immutability |
| **Default Isolation Level**| `READ COMMITTED` | `REPEATABLE READ` | `SERIALIZABLE` | N/A (Eventual Consistency) | N/A (Eventual / Consistent Reads) | N/A (Read uncommitted / latest block) |
| **Connection Architecture**| Process-based (`postgres` backend process per client) | Thread-based (Thread per client connection) | Goroutine / Thread-pool async gateway | Asynchronous non-blocking token ring | HTTP/2 API Gateway (Stateless HTTPS calls) | Multi-threaded vectorized pipeline |
| **Replication Mechanism**| Physical Streaming Replication (WAL) or Logical | Asynchronous / Semi-Sync Binary Log (GTID) | Synchronous Raft Consensus per range partition | Peer-to-Peer Dynamo ring with Gossip protocol | Multi-AZ synchronous consensus (Paxos-variant) | ZooKeeper / Keeper coordinated replication |
| **Horizontal Write Scaling**| Sharding required (Citus or application-level) | Sharding required (Vitess or application-level) | Native automatic range rebalancing & sharding | Native hash ring token partitioning | Native partition key hashing across storage nodes | Sharding across cluster nodes with distributed tables |
| **Best Used For** | Complex queries, financial ledgers, spatial (PostGIS), JSONB, strict ACID | High-throughput web applications, read-heavy workloads, e-commerce catalogs | Multi-cloud distributed transactions, disaster survival, zero-downtime geo-scale | Massive write-heavy time-series, IoT telemetry, chat logs | Serverless apps, low-latency key-value lookups, AWS ecosystems | Real-time analytics dashboards, aggregations over billions of rows |
| **Worst Used For** | Massive write-heavy logging exceeding 100k writes/sec single node | Extreme horizontal writes without sharding middleware | Low-latency single-digit microsecond caching | Complex multi-table relational joins and foreign key constraints | Analytical range queries over non-indexed attributes | Transactional OLTP point updates and single-row mutations |

---

## ⚖️ Deep Dive: PostgreSQL vs. MySQL Architecture

### 1. Clustered Table vs. Heap Storage
- **MySQL (InnoDB):** Every InnoDB table is physically organized as a **Clustered Index** structured as a B+Tree keyed by the Primary Key. The table leaf nodes contain the actual row data.
  - *Advantage:* Primary key lookups are extremely fast ($\mathcal{O}(\log N)$ direct seek to data).
  - *Tradeoff:* Every secondary index stores the Primary Key value rather than a direct row pointer. A secondary index lookup requires a **Secondary Index Seek $\rightarrow$ Primary Key Lookup (Bookmark Lookup)** unless covered.
- **PostgreSQL:** Organizes tables as **Heap Files**. Rows are inserted into the first available space in an 8KB page. Indexes (including Primary Key) are secondary B+Trees that point directly to the row's physical tuple ID (`ItemPointer` / `ctid`: Page number + Offset).
  - *Advantage:* Secondary index lookups point directly to physical page offsets without double-index traversing.
  - *Tradeoff:* Modifying any indexed row creates a new tuple version in the heap, causing table bloat that requires `VACUUM`.

### 2. Process-Per-Connection vs. Thread-Per-Connection
- **PostgreSQL:** Uses a **Process-per-connection** model. When a client connects, the master `postmaster` process forks a dedicated `postgres` operating system process consuming 5MB–10MB of private virtual memory.
  - *Consequence:* PostgreSQL cannot handle 10,000 direct connections. A connection pooler like **PgBouncer** or **HikariCP** is mandatory in production!
- **MySQL:** Uses a **Thread-per-connection** model. Connections are lightweight threads allocated from an internal thread pool, consuming significantly less memory per connection than PostgreSQL processes.

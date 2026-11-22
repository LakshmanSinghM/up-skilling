# Module 19: Distributed Databases & Consensus — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Tunable Consistency Verification
In a 5-node Cassandra cluster ($N = 5$):
1. What write consistency level and read consistency level are required to guarantee strong consistency with maximum write performance?
2. What happens if a write is executed with `W = ONE` and a read is executed with `R = ONE`?

#### Solution:
1. To maximize write speed while guaranteeing strong consistency ($R + W > N$):
   - Set Write Consistency: $W = \text{ONE}$ ($W = 1$).
   - Set Read Consistency: $R = \text{ALL}$ ($R = 5$).
   - Verification: $R + W = 5 + 1 = 6 > 5$. Strong consistency is guaranteed, but read availability is brittle (if 1 node is down, reads fail).
   - In production, balanced quorum is preferred: $W = \text{QUORUM} (3)$ and $R = \text{QUORUM} (3) \implies 3 + 3 = 6 > 5$.
2. If $W = \text{ONE}$ and $R = \text{ONE}$: $R + W = 1 + 1 = 2 \le 5$. The read set and write set may not overlap. Readers will experience **Eventual Consistency** and may read stale historical data until read repair or anti-entropy background synchronization completes.

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why do LSM-Tree storage engines achieve significantly higher write throughput than B+Tree engines?
**Answer:**
- In a **B+Tree** engine (Postgres/MySQL), updating a row requires an in-place update of an 8KB/16KB page on disk. Random updates across a 500GB table force the storage controller to perform thousands of random disk read-modify-write operations, rapidly saturating disk IOPS and causing B+Tree page splits.
- In an **LSM-Tree** engine (Cassandra, RocksDB, Pebble), every write is appended sequentially to an in-memory sorted structure (MemTable) and an append-only commit log on disk. When the MemTable is full, it is flushed to disk as a single large, contiguous, immutable file (SSTable). By eliminating random in-place disk overwrites and converting all writes into sequential I/O, LSM-trees achieve $10\times$ higher write throughput on physical storage hardware.

---

### Q2: What is Multi-Raft in CockroachDB and why is it preferred over a single cluster-wide Raft group?
**Answer:**
In a distributed database holding hundreds of terabytes of data, running a single Raft consensus group across all nodes would create a catastrophic bottleneck: a single leader node would have to sequence, propose, and replicate every single write in the entire enterprise.
CockroachDB uses **Multi-Raft**: the global keyspace is partitioned into small 64MB contiguous ranges. Each 64MB range forms an **independent Raft consensus group** with its own leader and followers spread across different nodes. Thousands of Raft groups operate concurrently in parallel across the cluster. A write to Range 1 does not block or coordinate with a write to Range 2, achieving linear horizontal scale across hundreds of physical servers.

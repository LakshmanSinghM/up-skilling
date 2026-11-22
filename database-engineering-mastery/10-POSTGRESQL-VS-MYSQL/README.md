# Module 10: PostgreSQL vs. MySQL Architecture & Tradeoffs

Welcome to **Module 10: PostgreSQL vs. MySQL**. This module provides an exhaustive, head-to-head architectural and operational comparison between the two dominant open-source relational databases.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Storage Engine Architecture:** Heap Files (PostgreSQL) vs. Clustered Indexes (MySQL InnoDB).
2. **Process vs. Thread Concurrency:** Forked backend processes vs. Thread pool workers.
3. **MVCC Implementation:** In-place update with tuple versioning in heap (Postgres) vs. Undo log rollback segments (MySQL).
4. **Locking & Concurrency:** Row locks, predicate locks, Gap locks, Next-Key locks.
5. **Query Optimizer:** CBO capabilities, Join algorithms (Hash Join, Merge Join, Nested Loops).
6. **Extensibility & Data Types:** JSONB, Arrays, PostGIS vs. MySQL JSON and generated columns.
7. **High Availability & Replication:** Physical Streaming Replication vs. Binlog/GTID Group Replication.
8. **When to Choose Which:** Decision matrices for enterprise backends.

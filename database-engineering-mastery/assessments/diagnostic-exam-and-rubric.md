# Senior Database Engineering Diagnostic Exam & Competency Rubric

## Part 1: 30-Question Senior Diagnostic Exam

### Section A: Relational Design & SQL (Modules 01–05)
1. Explain three-valued logic (`TRUE`, `FALSE`, `UNKNOWN`) and why `WHERE col NOT IN (SELECT nullable_col FROM t)` can return zero rows.
2. When does `ON DELETE CASCADE` cause production outages, and why should large parent-child deletes often be soft-deleted or batched in code instead?
3. Explain the logical execution order of a SQL query (`FROM/JOIN` -> `WHERE` -> `GROUP BY` -> `HAVING` -> `SELECT` -> `DISTINCT` -> `ORDER BY` -> `LIMIT`).
4. Compare `ROW_NUMBER()`, `RANK()`, and `DENSE_RANK()` when two rows tie.
5. Contrast BCNF vs 3NF and describe a concrete high-traffic scenario where intentional denormalization is justified.

### Section B: Indexing, Engines & Concurrency (Modules 06–11)
6. Given `INDEX (tenant_id, status, created_at)`, which predicates can use the index via B+Tree range/prefix scan, and which cannot?
7. What is an **Index-Only Scan** in PostgreSQL, and how does the Visibility Map prevent heap fetches?
8. Contrast PostgreSQL MVCC (tuple versions in heap + `VACUUM`) vs MySQL InnoDB MVCC (in-place clustered index update + Undo Log).
9. Explain InnoDB **Next-Key Locks** (Record Lock + Gap Lock) and how they prevent Phantom Reads under `REPEATABLE READ`.
10. Why does PostgreSQL `REPEATABLE READ` (Snapshot Isolation) permit Write Skew, and how does `SERIALIZABLE` (SSI) detect it?
11. Interpret `Buffers: shared hit=12 read=8400` in PostgreSQL `EXPLAIN (ANALYZE, BUFFERS)`.
12. Calculate optimal HikariCP pool size on an 8-core PostgreSQL node and explain why setting `maximum-pool-size: 200` per pod hurts throughput.

### Section C: Distributed Systems, Scale & Operations (Modules 12–26)
13. Contrast **CAP** vs **PACELC** for Cassandra (`PA/EL`) vs Spanner/CockroachDB (`PC/EC`).
14. Explain how PostgreSQL **Transaction ID (TXID) Wraparound** happens and which metric alerts on it.
15. Why do server-side prepared statements break when using **PgBouncer** in `pool_mode = transaction`?
16. Explain the difference between **Cache Stampede**, **Cache Penetration**, and **Cache Avalanche**, with one production defense for each.
17. Why does the **Transactional Outbox + Debezium CDC** pattern solve the dual-write problem without 2PC?
18. What happens to PostgreSQL disk usage if a Debezium replication slot becomes inactive for days?
19. Why is **Keyset (Cursor) Pagination** $O(1)$ while `OFFSET 1000000` is $O(N)$?
20. In Spring Boot dynamic read/write routing, why is `LazyConnectionDataSourceProxy` mandatory?
21. Why must a Redisson distributed lock be acquired *outside* Spring's `@Transactional` boundary?
22. Compare **Row-Level Security (`SET LOCAL`)** vs **Schema-per-Tenant** at 5,000 SaaS tenants.
23. Why do cross-continent synchronous Raft writes (India ↔ EU ↔ US) have a ~120–200 ms latency floor?
24. How does a hybrid social-feed architecture avoid the "celebrity fan-out" bottleneck?
25. Explain how `FOR UPDATE SKIP LOCKED` eliminates lock contention in job queues and ticket booking.
26. Why should you run `CREATE INDEX CONCURRENTLY` and set `lock_timeout = '2s'` during production Flyway migrations?
27. Compare PostgreSQL `BRIN` vs `B-Tree` indexes on a 500M-row append-only event log.
28. Explain why ClickHouse `MergeTree` outperforms PostgreSQL by 10x–50x on 30-day multi-column aggregations.
29. How do you safely execute Point-In-Time Recovery (PITR) after an accidental `DELETE` without `WHERE`?
30. Explain deterministic lock ordering (`min(id), max(id)`) in banking transfers to eliminate deadlocks.

---

## Part 2: Senior Database Engineer Competency Rubric

| Competency Area | Junior / Mid Level | Senior Backend Engineer Target |
|-----------------|-------------------|-------------------------------|
| **Schema & SQL** | Writes CRUD & basic joins | Designs composite keys, partitions, window functions, CTEs, and RLS policies |
| **Query Tuning** | Adds single-column indexes blindly | Reads `EXPLAIN (ANALYZE, BUFFERS)`, builds covering/partial indexes, replaces `OFFSET` with keyset cursors |
| **Concurrency** | Uses `@Transactional` by default | Diagnoses deadlocks, gap locks, write skew; applies `SKIP LOCKED`, optimistic `@Version`, deterministic ordering |
| **Spring & Pooling** | Default HikariCP + OSIV enabled | Disables OSIV, sizes pools via Little's Law/core count, uses `LazyConnectionDataSourceProxy` & PgBouncer |
| **Distributed Data** | Dual-writes DB + Kafka | Uses Transactional Outbox + Debezium, Redis Stampede defenses, idempotent consumers, geo-partitioning |
| **Operations** | Reacts to CPU 100% alerts | Tracks cache hit ratio, replication lag, TXID age; runs zero-downtime Flyway migrations & PITR playbooks |

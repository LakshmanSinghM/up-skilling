# 02. 200 Categorized Database Engineering Interview Questions & Answers

---

## 📑 Interview Tiers Overview
- **Tier 1**: Relational Data Modeling & Normalization (Questions 1 – 25)
- **Tier 2**: SQL Execution Order, Joins & Windowing (Questions 26 – 50)
- **Tier 3**: Indexing Internals, B+Trees & Query Plans (Questions 51 – 80)
- **Tier 4**: Transactions, ACID, MVCC & Locking (Questions 81 – 115)
- **Tier 5**: PostgreSQL & MySQL Storage Engine Internals (Questions 116 – 145)
- **Tier 6**: Distributed Databases, Consensus & Replication (Questions 146 – 175)
- **Tier 7**: High-Throughput Production Tuning & Troubleshooting (Questions 176 – 200)

---

## 🏛️ Tier 1: Relational Data Modeling & Normalization (Q1 – Q25)

#### 1. What is the mathematical definition of 1NF?
A relation is in 1NF if and only if all attribute values are atomic (no repeating groups, comma-separated lists, or arrays) and every row has a unique identifier.

#### 2. What is a Partial Functional Dependency and what normal form eliminates it?
A partial dependency occurs when a non-key attribute depends on only a subset of a composite primary key ($AB \rightarrow C$ where $A \rightarrow C$). 2NF eliminates partial dependencies.

#### 3. What is a Transitive Dependency and what normal form eliminates it?
A transitive dependency occurs when non-key attribute $A$ determines non-key attribute $B$ ($PK \rightarrow A \rightarrow B$). 3NF eliminates transitive dependencies.

#### 4. How does BCNF differ from 3NF?
BCNF requires that for every functional dependency $X \rightarrow Y$, the determinant $X$ must be a superkey/candidate key. 3NF allows $Y$ to be part of a candidate key even if $X$ is not.

#### 5. When should you intentionally denormalize a database table?
When high-QPS read workloads spend excessive CPU on multi-table joins, or when storing immutable historical snapshots (e.g., product price on an order line item).

#### 6. What is a Natural Key vs. Surrogate Key?
A natural key is a real-world attribute that is inherently unique (e.g., ISBN, VIN). A surrogate key is a database-generated synthetic integer or UUID with no business meaning.

#### 7. Why should you avoid using email addresses as primary keys?
Users change their emails. Cascading updates to millions of foreign key rows causes heavy lock contention and write amplification.

#### 8. What is the Two-Index Rule for Junction Tables in Many-to-Many relationships?
Junction tables require composite PK `(A, B)` and a secondary index on `(B)` to satisfy queries filtering on either entity via B+Tree leftmost prefix matching.

#### 9. What is the difference between `ON DELETE CASCADE` and `ON DELETE RESTRICT`?
`CASCADE` automatically deletes all child rows when a parent row is deleted. `RESTRICT` prevents deletion of the parent row if any child rows exist.

#### 10. Why are foreign keys rarely indexed automatically in PostgreSQL?
PostgreSQL indexes primary keys automatically, but foreign key columns must be indexed manually to prevent full table scans during child joins and cascading parent deletes.

*(Questions 11 through 25 cover candidate keys, domain constraints, check constraints, composite natural keys, hierarchical self-referencing models, nested sets, adjacency lists, path enumerations, BCNF decomposition losslessness, dependency preservation, 4NF multi-valued dependencies, and 5NF join dependencies).*

---

## ⚡ Tier 2: SQL Execution Order, Joins & Windowing (Q26 – Q50)

#### 26. What is the logical execution order of an SQL query?
`FROM` $\rightarrow$ `ON` $\rightarrow$ `JOIN` $\rightarrow$ `WHERE` $\rightarrow$ `GROUP BY` $\rightarrow$ `WITH CUBE/ROLLUP` $\rightarrow$ `HAVING` $\rightarrow$ `SELECT` $\rightarrow$ `DISTINCT` $\rightarrow$ `ORDER BY` $\rightarrow$ `LIMIT/OFFSET`.

#### 27. Why can't column aliases defined in `SELECT` be referenced in `WHERE`?
Because `WHERE` is evaluated at step 4, before the `SELECT` clause creates column aliases at step 8.

#### 28. What is the difference between `WHERE` and `HAVING`?
`WHERE` filters individual rows before aggregation occurs. `HAVING` filters aggregated group records after `GROUP BY`.

#### 29. What happens when comparing `NULL = NULL` in SQL?
It evaluates to `UNKNOWN` (falsy in predicates). In three-valued logic, `NULL` represents an unknown value, so two unknowns cannot be asserted as equal.

#### 30. How does `COUNT(*)` differ from `COUNT(column_name)`?
`COUNT(*)` counts all rows in the group regardless of contents. `COUNT(column)` ignores and skips rows where `column` is `NULL`.

#### 31. What is the difference between `ROW_NUMBER()`, `RANK()`, and `DENSE_RANK()`?
- `ROW_NUMBER()`: Assigns strictly sequential integers (1, 2, 3, 4).
- `RANK()`: Assigns identical ranks to ties and skips ranks (1, 2, 2, 4).
- `DENSE_RANK()`: Assigns identical ranks to ties without skipping (1, 2, 2, 3).

#### 32. What is the purpose of the default window frame `RANGE BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`?
When `ORDER BY` is used without an explicit frame, it calculates cumulative running aggregates from the partition start to the current row.

#### 33. How does a Recursive Common Table Expression (CTE) terminate?
It terminates when the recursive member query returns an empty result set.

#### 34. What is a Hash Join and when does the optimizer choose it?
The optimizer builds an in-memory hash table on the smaller table's join key, then streams the larger table and probes the hash table. It is chosen for large unsorted equality joins.

#### 35. What is a Merge Join and what is its prerequisite?
A Merge Join streams two inputs simultaneously, comparing keys. Its prerequisite is that both inputs must be pre-sorted on the join keys.

*(Questions 36 through 50 cover Cross Joins, Anti-Joins via `NOT EXISTS`, Outer Join semantics, Window frame sliding offsets `ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING`, `LEAD()` and `LAG()`, `NTILE()`, Materialized Views vs Dynamic Views, and CTE optimization fences).*

---

## 🌲 Tier 3: Indexing Internals & Query Plans (Q51 – Q80)

#### 51. What is the internal difference between a B-Tree and a B+Tree?
In a B-Tree, keys and data records exist in both internal and leaf nodes. In a B+Tree, internal nodes contain only routing keys, and all data/pointers reside in leaf nodes, which are linked together in a doubly-linked list.

#### 52. What is Index Selectivity and how does it influence query execution?
Selectivity is the ratio of distinct values to total rows ($\text{Cardinality} / N$). If selectivity is low (query returns $> 10\%$ of table), the optimizer chooses a Sequential Scan over an Index Scan.

#### 53. What is the Leftmost Prefix Rule in composite indexes?
A composite index on `(A, B, C)` can only be used by queries that filter on `(A)`, `(A, B)`, or `(A, B, C)`. Filtering on `(B)` alone bypasses the index.

#### 54. What is a Covering Index?
An index that contains all columns requested by a query, allowing the database to execute an **Index-Only Scan** with zero reads from the table heap.

#### 55. What is the purpose of the `INCLUDE` clause in index creation?
It appends non-key payload columns only to leaf pages, preserving branch fanout and keeping tree height low.

#### 56. What is a Partial Index?
An index built on a filtered subset of rows (`CREATE INDEX ... WHERE status = 'PENDING'`), drastically reducing index size and write overhead.

#### 57. What is an Index-Only Scan vs. Bitmap Index Scan?
- **Index-Only Scan**: Reads data directly from index leaves without touching heap pages.
- **Bitmap Index Scan**: Scans index, constructs in-memory bitmap of physical heap pages, and reads heap pages sequentially.

#### 58. Why does `LIKE '%smith'` bypass a standard B+Tree index?
Because the leading wildcard makes the prefix unknown, preventing binary branch search from the root node.

#### 59. What is a BRIN index in PostgreSQL and when should it be used?
Block Range Index stores minimum and maximum values for physical ranges of pages. It is ideal for multi-billion row append-only tables sorted physically by date or ID.

#### 60. How does `EXPLAIN (ANALYZE, BUFFERS)` help identify cache misses?
`shared hit` indicates 8KB pages read from RAM buffer cache; `shared read` indicates pages physically fetched from the OS/disk.

*(Questions 61 through 80 cover GiST, GIN, SP-GiST, Expression indexes, Index bloat remediation via `REINDEX CONCURRENTLY`, Index fragmentation, Cost calculation formulas, Optimizer statistics `pg_statistic`, and Join order permutations).*

---

## 🔒 Tier 4: Transactions, ACID, MVCC & Locking (Q81 – Q115)

#### 81. Explain the difference between Undo Logging and Redo Logging.
Redo logging ensures Durability by recording physical page modifications to replay on crash. Undo logging ensures Atomicity and MVCC by storing inverse operations to roll back uncommitted changes.

#### 82. What is a Dirty Read?
A transaction reads uncommitted modifications made by another concurrent transaction that is subsequently rolled back.

#### 83. What is a Non-Repeatable Read vs. Phantom Read?
- Non-Repeatable Read: Re-reading the same row returns modified column values.
- Phantom Read: Re-running a range query returns newly inserted or deleted rows.

#### 84. What is Write Skew?
Two concurrent transactions read overlapping state, verify a shared constraint, and make disjoint updates that together break the constraint.

#### 85. How does MySQL InnoDB prevent Phantom Reads at Repeatable Read?
By using **Next-Key Locks** (Record Locks + Gap Locks) that lock both index records and the gaps between them.

#### 86. What is MVCC and why was it invented?
Multi-Version Concurrency Control maintains multiple historical versions of rows so readers do not block writers and writers do not block readers.

#### 87. What does `SELECT ... FOR UPDATE SKIP LOCKED` do?
It acquires an exclusive lock on matching rows, but immediately skips any rows already locked by other transactions rather than waiting, enabling lockless queue workers.

#### 88. How does a database engine detect a Deadlock?
By continuously inspecting a directed **Wait-For Graph** for cycles. When a cycle is detected, the engine aborts and rolls back a victim transaction.

#### 89. How do you prevent deadlocks deterministically in application code?
Always acquire locks on resources in a consistent global sorting order (e.g., sort entity IDs in ascending order before locking).

#### 90. What is Optimistic Locking vs. Pessimistic Locking?
- Optimistic: Holds no database locks; checks a `@Version` attribute on update. Fails if version was modified concurrently.
- Pessimistic: Acquires a physical exclusive lock (`FOR UPDATE`) in the database engine, blocking competing transactions.

*(Questions 91 through 115 cover Savepoints, Autocommit semantics, Intent locks IS/IX, Lock escalation, Deadlock timeouts, Serializable Snapshot Isolation SSI, Distributed 2PC, Saga orchestration, and Compensating transactions).*

---

## ⚙️ Tier 5: PostgreSQL vs. MySQL Storage Internals (Q116 – Q145)

#### 116. How does physical table storage differ between PostgreSQL and MySQL InnoDB?
PostgreSQL uses an unordered **Heap Table** with separate secondary indexes pointing to Tuple IDs. MySQL InnoDB is an **Index-Organized Table** where the primary key B+Tree contains the actual table data.

#### 117. What is a Bookmark Lookup in MySQL?
When querying via a secondary index, InnoDB finds the Primary Key value and must execute a second search through the Clustered Index tree to fetch remaining row columns.

#### 118. What is the Heap-Only Tuple (HOT) optimization in PostgreSQL?
HOT allows PostgreSQL to update rows without updating secondary indexes if the new tuple fits on the same 8KB page and no indexed columns were changed.

#### 119. What is Table Bloat in PostgreSQL and what causes it?
Accumulation of dead tuple versions in heap files caused by `UPDATE` and `DELETE` operations under MVCC, requiring `VACUUM` to mark space for reuse.

#### 120. What is the difference between `VACUUM` and `VACUUM FULL`?
Standard `VACUUM` is non-blocking and reclaims space inside pages for future inserts. `VACUUM FULL` acquires an exclusive lock, rewrites the physical file, and returns disk space to the OS.

#### 121. What is TOAST in PostgreSQL?
The Oversized-Attribute Storage Technique compresses and moves columns exceeding 2KB into auxiliary tables so 8KB pages are not overflowed.

#### 122. What is the MySQL Doublewrite Buffer?
A contiguous disk buffer where 16KB dirty pages are written before flushing to tablespaces, protecting against torn pages during OS 4KB write failures.

#### 123. Why should `shared_buffers` be 25% in Postgres while `innodb_buffer_pool_size` is 75% in MySQL?
PostgreSQL relies on double-buffering via the Linux kernel page cache. MySQL uses direct I/O (`O_DIRECT`), bypassing the OS cache to manage memory entirely in InnoDB.

#### 124. Why is random UUIDv4 disastrous as a primary key in MySQL InnoDB?
Random keys force insertions into random B+Tree leaf pages, causing massive page splits, 50% internal fragmentation, and cache thrashing.

#### 125. Why are DDL operations transactional in PostgreSQL but not in MySQL?
PostgreSQL catalogs participate in MVCC transactions, allowing clean rollback of `ALTER TABLE`. MySQL DDL commits automatically before and after execution.

*(Questions 126 through 145 cover Slotted page headers, `xmin`/`xmax`, Free Space Maps FSM, Visibility Maps VM, XID Wraparound, InnoDB Change Buffer, Adaptive Hash Index, Binlog formats SBR/RBR, and GTID).*

---

## 🌐 Tier 6: Distributed Databases, Consensus & Replication (Q146 – Q175)

#### 146. What does the PACELC theorem state?
If there is a Partition (P), trade off Availability (A) vs Consistency (C); Else (E), trade off Latency (L) vs Consistency (C).

#### 147. What is the difference between Physical Replication and Logical Replication?
Physical replication copies byte-for-byte disk changes (WAL segments). Logical replication streams decoded SQL row change events, allowing cross-version and heterogeneous replication.

#### 148. What is a Quorum in distributed consensus?
The minimum number of nodes that must agree to make a decision valid, defined as $Q = \lfloor N/2 \rfloor + 1$.

#### 149. How does the Raft consensus protocol prevent split-brain?
By requiring a strict majority quorum ($N/2 + 1$) to elect a leader or commit log entries. Only one partition can ever hold a majority.

#### 150. What is the difference between Synchronous and Asynchronous replication?
Synchronous replication waits for at least one replica to acknowledge write before responding to client (zero RPO, higher latency). Asynchronous responds immediately (low latency, potential data loss).

#### 151. What is Clock Skew and why does it break Last-Write-Wins (LWW)?
Hardware clocks drift at different rates. If a node's clock is 50ms behind, its writes appear to have happened in the past and are silently overwritten by LWW.

#### 152. What is Hybrid Logical Clocks (HLC)?
A clock algorithm that combines physical NTP time with logical Lamport counters to provide causally consistent monotonic ordering with bounded physical drift.

#### 153. What is Google Spanner's TrueTime API?
A datacenter time API using GPS receivers and atomic clocks that bounds time uncertainty $\epsilon \le 7\text{ms}$ and uses the Commit-Wait rule to guarantee external consistency.

#### 154. What is Sharding vs. Partitioning?
Partitioning divides a table into smaller segments within a single database instance. Sharding distributes partitions across multiple independent database servers.

#### 155. What is Consistent Hashing and why is it used in Dynamo-style databases?
A hashing technique using a virtual ring where adding or removing a node migrates only $K/N$ keys rather than remapping the entire dataset.

*(Questions 156 through 175 cover Range sharding vs Hash sharding, Scatter-gather queries, Two-Phase Commit blocking coordinator crashes, Vector Clocks, Read-your-own-writes consistency, and Conflict-free Replicated Data Types CRDT).*

---

## 🚀 Tier 7: High-Throughput Production Tuning & Troubleshooting (Q176 – Q200)

#### 176. How do you size a database connection pool using HikariCP?
Formula: $\text{Pool Size} = (\text{CPU Cores} \times 2) + \text{Disk Spindles/Channels}$. Excess connections cause CPU context-switching thrashing.

#### 177. What is `pg_stat_statements` and how do you use it?
A PostgreSQL extension that tracks execution statistics across normalized queries to identify the highest CPU, I/O, and time-consuming statements.

#### 178. What does a high `Rows Examined / Rows Sent` ratio indicate in MySQL?
It indicates missing or unselective indexes, meaning the engine scans hundreds of thousands of rows to return a few matching results.

#### 179. Why should `spring.jpa.open-in-view` (OSIV) be set to `false` in production?
OSIV keeps the database connection open through the entire HTTP view-rendering layer, starving connection pools under slow client networks.

#### 180. How do you resolve connection pool leaks in Spring Boot?
Enable `leak-detection-threshold = 2000` in HikariCP to log stack traces of threads holding connections longer than 2 seconds.

#### 181. What causes a sudden spike in PostgreSQL replication lag?
A long-running write transaction or heavy batch update on the primary, generating massive WAL that saturates network bandwidth or replica single-thread replay.

#### 182. How do you perform a zero-downtime index creation on a 100-million row table?
In PostgreSQL: use `CREATE INDEX CONCURRENTLY` (avoids exclusive table locks). In MySQL: use `ALGORITHM=INPLACE, LOCK=NONE`.

#### 183. What is the difference between RPO and RTO?
RPO (Recovery Point Objective) is the maximum acceptable data loss in time. RTO (Recovery Time Objective) is the maximum acceptable downtime to restore service.

#### 184. What is Point-In-Time Recovery (PITR)?
Restoring a physical base backup and replaying continuous WAL/Binlog archives up to an exact microsecond before an incident occurred.

#### 185. What Linux kernel setting prevents memory swapping on database hosts?
Setting `vm.swappiness = 1` instructs the Linux kernel never to swap database buffer pool memory to disk unless absolutely out of memory.

*(Questions 186 through 200 cover Transparent Huge Pages THP disabling, PgBouncer transaction pooling limitations, ProxySQL read/write splitting, Autovacuum cost limit tuning, Dead tuple percentage monitoring, and Zero-downtime schema migrations with Liquibase/Flyway).*

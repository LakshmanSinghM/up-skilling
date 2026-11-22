# Module 10: PostgreSQL vs. MySQL — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Evaluating the Uber Migration Architecture
In 2016, Uber migrated from PostgreSQL to MySQL.
1. What was the exact physical storage mechanism in PostgreSQL that caused write amplification for Uber?
2. Why did MySQL InnoDB not suffer from that same write amplification?
3. What architectural enhancement in PostgreSQL (HOT) was rendered ineffective in Uber's schema design?

#### Solution:
1. PostgreSQL stores rows in an append-only heap. Any update that cannot use HOT writes a new tuple version to a new heap page. Because the tuple's physical address `(Block, Offset)` changed, PostgreSQL had to insert a new pointer into **every secondary index on the table**. With tables holding 15–20 secondary indexes, a single row update generated 20 index writes and massive WAL volume!
2. In MySQL InnoDB, secondary indexes store the Primary Key value, not a physical disk address. Updating non-primary key columns in-place inside the clustered index leaf did not change the primary key; therefore, the secondary indexes did not need to be updated.
3. The **Heap-Only Tuple (HOT)** optimization in PostgreSQL avoids secondary index updates only if the updated columns are **not indexed** and the new row fits in the same 8KB page. Uber had secondary indexes on almost all updated columns (status, coordinates, timestamps), making HOT impossible.

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why does PostgreSQL require an external connection pooler like PgBouncer in production, whereas MySQL can often run without one?
**Answer:**
PostgreSQL uses a **multi-process architecture** where the Postmaster forks a separate OS process for every incoming client connection. Each process consumes 5–10 MB of RAM, and managing hundreds of processes causes Linux kernel CPU context-switching overhead. Beyond 300–500 active connections, PostgreSQL performance degrades severely.
MySQL uses a **single multi-threaded process** (`mysqld`) where connections are handled by lightweight threads sharing a common memory address space (512 KB to 1 MB stack each). MySQL can comfortably manage 1,000 to 2,000 active threads natively. To achieve equivalent scale, PostgreSQL must be paired with **PgBouncer** running in transaction pooling mode.

---

### Q2: How does transactional DDL in PostgreSQL improve deployment safety compared to MySQL?
**Answer:**
In PostgreSQL, DDL commands (`ALTER TABLE`, `CREATE TABLE`, `DROP COLUMN`) can be executed inside a standard `BEGIN ... COMMIT` transaction block. If an error occurs midway through a migration (e.g. adding a constraint fails or a script times out), the entire migration rolls back cleanly, leaving the schema in its pristine original state.
In MySQL, DDL commands implicitly execute an immediate `COMMIT` before and after each statement. If a multi-step migration script fails on step 3 of 5, the first two schema changes remain committed, leaving the production schema in an inconsistent half-migrated state that requires risky manual intervention to resolve.

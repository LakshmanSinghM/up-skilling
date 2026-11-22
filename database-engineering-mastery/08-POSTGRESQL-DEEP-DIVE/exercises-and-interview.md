# Module 08: PostgreSQL Deep Dive — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Detecting and Diagnosing Table Bloat
You observe that an `orders` table takes 45 GB of disk space, but contains only 5 million rows. A row averages 200 bytes ($5,000,000 \times 200 = 1\text{ GB}$). The table is bloated by $>95\%$!
Write a SQL query using `pg_stat_user_tables` to identify dead tuple counts and explain why standard `VACUUM` won't shrink the file size.

#### Solution:
```sql
SELECT 
    schemaname,
    relname AS table_name,
    n_live_tup AS live_tuples,
    n_dead_tup AS dead_tuples,
    ROUND(100.0 * n_dead_tup / NULLIF(n_live_tup + n_dead_tup, 0), 2) AS dead_tuple_percent,
    last_vacuum,
    last_autovacuum
FROM pg_stat_user_tables
WHERE relname = 'orders';
```
- **Why `VACUUM` doesn't shrink the 45 GB file**: Standard `VACUUM` marks dead slots as available inside the existing 8KB pages so new `INSERT`s can reuse them. It cannot release space back to the operating system unless pages at the very end of the file happen to become completely empty.
- **Production Solution without Downtime**: Use `pg_repack` (a third-party PostgreSQL utility that creates a shadow table, mirrors live writes via triggers, and swaps file filenodes atomically without taking an exclusive table lock).

---

### Exercise 2: Sizing PostgreSQL Memory for a 32GB RAM Dedicated Server
Given a dedicated Linux host with 32 GB RAM running PostgreSQL 16 for a high-concurrency Spring Boot application (200 active connections), calculate the optimal values for:
1. `shared_buffers`
2. `work_mem`
3. `maintenance_work_mem`
4. `effective_cache_size`

#### Solution:
1. `shared_buffers = 8GB` ($25\%$ of 32 GB RAM, leaving 24 GB for the Linux OS kernel page cache).
2. `work_mem = 16MB` (Maximum theoretical memory per complex query: $16\text{ MB} \times 4 \text{ ops} \times 200 \text{ connections} \approx 12.8\text{ GB}$, fitting comfortably within OS RAM).
3. `maintenance_work_mem = 1GB` (Accelerates `VACUUM`, `CREATE INDEX`, and schema migrations).
4. `effective_cache_size = 24GB` ($75\%$ of total system RAM; informs the query planner of total RAM available for caching across PostgreSQL buffer pool and Linux OS file cache).

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: What is Heap-Only Tuple (HOT) optimization in PostgreSQL and what are the two mandatory conditions required for it to occur?
**Answer:**
HOT allows PostgreSQL to update a tuple without inserting new pointers into any of the table's secondary indexes.
- Normally, an `UPDATE` moves the tuple to a new heap page location, which forces an index update on all secondary indexes.
- With HOT, if:
  1. The new tuple version fits inside the **exact same 8 KB heap page** as the old version, and
  2. **None of the columns modified** by the `UPDATE` are part of any secondary index,
  PostgreSQL links the old tuple directly to the new tuple inside the page using a private line-pointer chain. Secondary indexes continue pointing to the original line pointer. This avoids index bloat and drastically reduces disk writes.

---

### Q2: Why does PostgreSQL recommend setting `shared_buffers` to only 25% of RAM, whereas MySQL InnoDB recommends 70-80% for `innodb_buffer_pool_size`?
**Answer:**
PostgreSQL relies on a **double-buffering** model. It uses the standard POSIX `read()` and `write()` system calls, meaning all disk pages pass through the Linux Operating System Page Cache (Kernel Cache). Setting `shared_buffers` too high (e.g., 80%) leads to double caching of data in both PostgreSQL and the Linux kernel, wasting memory and creating heavy context-switching overhead.
In contrast, MySQL InnoDB opens data files using `O_DIRECT` (bypassing the operating system page cache entirely). InnoDB manages its own buffer pool directly from raw disk, so it requires 70% to 80% of host RAM allocated directly to `innodb_buffer_pool_size`.

---

### Q3: What is "Transaction ID (XID) Wraparound" in PostgreSQL and how is it prevented?
**Answer:**
PostgreSQL transaction IDs are 32-bit unsigned integers, providing ~4.29 billion IDs. PostgreSQL uses modular comparisons where half of the 4 billion range is "past" and half is "future". If a database runs 2 billion transactions without maintenance, old transaction IDs would wrap around and suddenly appear to have occurred in the future, rendering existing rows invisible!
To prevent this, PostgreSQL requires **freezing** old tuples. When a tuple's inserting transaction ID is sufficiently old (`vacuum_freeze_min_age`), autovacuum marks the tuple header with the `HEAP_XMIN_FROZEN` bit in `t_infomask`, which hardcodes its visibility to "in the permanent past". If the system approaches `autovacuum_freeze_max_age` (200 million transactions before wraparound), PostgreSQL engages aggressive autovacuuming, and if ignored, will enter read-only safety shutdown.

# Module 06: Indexing & Query Execution — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Leftmost Prefix Debugging
Given the composite index:
```sql
CREATE INDEX idx_user_metrics ON user_metrics (tenant_id, metric_type, recorded_at);
```
State whether the index is used (and to what degree) for each of the following queries:
1. `WHERE tenant_id = 42 AND metric_type = 'CPU' AND recorded_at > '2026-01-01'`
2. `WHERE metric_type = 'CPU' AND recorded_at > '2026-01-01'`
3. `WHERE tenant_id = 42 AND recorded_at > '2026-01-01'`
4. `WHERE tenant_id = 42 AND metric_type LIKE 'MEM%' AND recorded_at > '2026-01-01'`

#### Solution:
1. **Fully utilized**: All 3 columns used. Equality on first 2 columns, range on the 3rd.
2. **Not utilized (Full Table Scan)**: Violates Leftmost Prefix Rule (`tenant_id` is missing).
3. **Partially utilized**: Only `tenant_id` is sought in the B+Tree. Because `metric_type` is skipped, `recorded_at` cannot be used for index seek, requiring leaf-level filtering.
4. **Partially utilized**: Equality on `tenant_id`, range seek on `metric_type LIKE 'MEM%'`. `recorded_at` is only used as an index filter, not a seek predicate, because range stops B+Tree branch traversal.

---

### Exercise 2: Covering Index Optimization
A slow query in production runs 15,000 times per second:
```sql
SELECT first_name, last_name, email FROM users WHERE email = ?;
```
Currently, `idx_users_email` exists on `(email)`. The database CPU is pinned at 90% due to heap buffer reads. Design an index that eliminates all heap reads.

#### Solution:
```sql
-- PostgreSQL:
CREATE INDEX idx_users_email_covering ON users (email) INCLUDE (first_name, last_name);

-- MySQL:
CREATE INDEX idx_users_email_covering ON users (email, first_name, last_name);
```
Result: Transforms the execution plan into an **Index-Only Scan**, reducing I/O to 0 heap pages!

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why does a query sometimes choose a Sequential Scan even when an Index exists on the filtered column?
**Answer:**
A Cost-Based Optimizer evaluates the total expected cost. If a query matches a significant portion of the table (typically $>5\%\text{ to }15\%$ depending on table size and configuration), using an index requires:
1. Traversing the B+Tree to identify leaf TIDs.
2. Performing thousands of random disk/buffer page lookups in the heap.
Random page reads (`random_page_cost`) are significantly more expensive than streaming contiguous blocks sequentially from disk (`seq_page_cost`). Therefore, when selectivity is low, the sequential scan is physically faster.

---

### Q2: How does MySQL InnoDB's Clustered Index impact Secondary Index lookups compared to PostgreSQL's Heap model?
**Answer:**
- In **MySQL InnoDB**, the primary key B+Tree stores the actual table row in its leaf nodes. Every secondary index stores the primary key value as its pointer. A secondary index seek must therefore perform a second traversal into the Primary Key B+Tree (Index Double Seek / Bookmark Lookup), unless the query is completely satisfied by the secondary index (covering index).
- In **PostgreSQL**, tables are unordered heaps. Both primary keys and secondary indexes store direct Tuple Identifiers (`TID` = Block Number + Item Number). A secondary index directly targets the heap block in a single hop. However, updates in Postgres require rewriting secondary index pointers unless the Heap-Only Tuple (HOT) optimization applies.

---

### Q3: What is the difference between an Index Scan and a Bitmap Index Scan in PostgreSQL?
**Answer:**
- **Index Scan**: Traverses the B+Tree and for each matching tuple immediately fetches the corresponding heap page. If matching rows are spread randomly across disk, this generates random I/O.
- **Bitmap Index Scan**: Scans the index first and builds a dynamic bitmap in memory (a bitmap where each bit represents a physical heap page containing matching tuples). Then, **Bitmap Heap Scan** visits the physical pages in strict sequential disk order, minimizing disk head movement and maximizing SSD read-ahead efficiency.

---

### Q4: Why shouldn't you use random UUIDv4 as a Primary Key in MySQL InnoDB?
**Answer:**
In MySQL InnoDB, the table is physically stored in primary key order (Clustered Index). Inserting random UUIDv4 strings forces random inserts across the entire B+Tree leaf space. When a leaf page fills up, InnoDB is forced to perform **Page Splits** (splitting a 16KB page into two 8KB pages). This leads to:
1. Severe index fragmentation and $>50\%$ wasted disk space.
2. Constant flushing of dirty pages across random disk addresses.
3. Rapid buffer pool cache thrashing.
*Best practice*: Use sequential identifiers such as BIGINT autoincrement, ULID, or UUIDv7 (time-ordered).

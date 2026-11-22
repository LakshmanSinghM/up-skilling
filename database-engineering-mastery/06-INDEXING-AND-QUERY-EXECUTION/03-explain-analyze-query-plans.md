# 03. Query Plans, Profiling & EXPLAIN ANALYZE

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Deconstruct database execution plans produced by `EXPLAIN` and `EXPLAIN (ANALYZE, BUFFERS)`.
- Differentiate between **Estimated Cost** and **Actual Execution Metrics** (loops, time, buffers).
- Identify and compare the core database scan nodes: **Seq Scan**, **Index Scan**, **Index-Only Scan**, and **Bitmap Index Scan**.
- Compare the three relational join algorithms: **Nested Loop**, **Hash Join**, and **Merge Join**.
- Diagnose buffer pool misses, index degradation, and inaccurate optimizer statistics (`pg_statistic`).

---

## 2. The Cost-Based Optimizer (CBO) Architecture

When a SQL query arrives at the database engine, it passes through four stages:

```mermaid
flowchart TD
    SQL["Incoming SQL Query"] --> Parser["1. Parser & Lexer\n(Syntax check, AST generation)"]
    Parser --> Rewriter["2. Query Rewriter\n(Expands Views, applies security policies)"]
    Rewriter --> Planner["3. Cost-Based Optimizer / Planner\n(Generates candidate trees, computes disk & CPU cost)"]
    Planner --> Executor["4. Execution Engine\n(Fetches pages from Buffer Pool / Disk, streams rows)"]

    Stats[("System Catalog & Statistics\npg_statistic / information_schema")] -.->|Estimates Selectivity & Rows| Planner
```

### The Cost Mathematical Formula (PostgreSQL)
The optimizer computes an abstract score called **Cost** (measured relative to 1 sequential page read):
$$\text{Total Cost} = (N_{\text{pages}} \times \text{seq\_page\_cost}) + (N_{\text{random\_pages}} \times \text{random\_page\_cost}) + (N_{\text{tuples}} \times \text{cpu\_tuple\_cost}) + (N_{\text{operators}} \times \text{cpu\_operator\_cost})$$

Default weights in `postgresql.conf`:
- `seq_page_cost = 1.0`
- `random_page_cost = 4.0` (Historically tuned for spinning HDDs; in modern NVMe SSD environments, recommended: `1.1` to `1.2`!)
- `cpu_tuple_cost = 0.01`
- `cpu_operator_cost = 0.0025`

---

## 3. Database Scan Methods Compared

```mermaid
flowchart TD
    subgraph ScanMethods["Scan Methods"]
        SS["1. Sequential Scan\nReads every page from disk block 1 to N.\nOptimal when reading > 15% of table."]
        IS["2. Index Scan\nSeeks B+Tree leaf -> Reads single Heap page.\nOptimal for small row counts (< 5%)."]
        IOS["3. Index-Only Scan\nReads B+Tree leaf directly; ZERO Heap reads.\nRequires page to be marked clean in Visibility Map."]
        BIS["4. Bitmap Index Scan + Bitmap Heap Scan\nScans index, builds in-memory bitmap of pages,\nthen reads heap pages in sequential physical order!"]
    end
```

### Understanding Bitmap Index Scan
When an index matches 5,000 rows scattered across 1,000 pages:
- A regular **Index Scan** would cause 5,000 random I/O seeks back and forth across disk blocks.
- A **Bitmap Index Scan** creates an in-memory bit array: `Page 1 [bit 1], Page 4 [bit 1], Page 10 [bit 1]...`
- Then **Bitmap Heap Scan** reads the pages **in physical disk order**, transforming random I/O into sequential page reads!

---

## 4. Relational Join Algorithms

The optimizer chooses between three fundamental join mechanics:

| Join Algorithm | Mechanism | Time Complexity | Optimal Use Case |
| :--- | :--- | :--- | :--- |
| **Nested Loop** | Outer loop scans table A; for each row, performs an inner index seek on table B. | $\mathcal{O}(N \times \log M)$ | One small table (or single filtered row) joined to an indexed large table. |
| **Hash Join** | Reads entire inner table into an in-memory hash table in RAM (`work_mem`). Then streams outer table and probes hash table. | $\mathcal{O}(N + M)$ | Large unsorted datasets with equality joins (`ON a.id = b.a_id`). |
| **Merge Join** | Both tables must be sorted by the join key. Merges both streams sequentially like merge sort. | $\mathcal{O}(N + M)$ | Large pre-sorted datasets (e.g., indexed order) or queries requiring sorted output. |

---

## 5. Deconstructing `EXPLAIN (ANALYZE, BUFFERS)`

To profile a query in production, **never** rely on basic `EXPLAIN`. Always use:
```sql
EXPLAIN (ANALYZE, BUFFERS, VERBOSE, SETTINGS)
SELECT c.first_name, o.order_id, o.status
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
WHERE o.status = 'PENDING' AND c.city = 'San Francisco';
```

### Anatomy of the Output:
```text
Hash Join  (cost=15.40..42.80 rows=12 width=45) (actual time=0.120..0.340 rows=8 loops=1)
  Hash Cond: (o.customer_id = c.customer_id)
  Buffers: shared hit=18 read=2
  ->  Bitmap Heap Scan on orders o  (cost=4.20..28.50 rows=50 width=20) (actual time=0.040..0.110 rows=48 loops=1)
        Recheck Cond: (status = 'PENDING'::text)
        Buffers: shared hit=4 read=1
        ->  Bitmap Index Scan on idx_orders_status  (cost=0.00..4.19 rows=50 width=0) (actual time=0.020..0.020 rows=48 loops=1)
              Index Cond: (status = 'PENDING'::text)
              Buffers: shared hit=2
  ->  Hash  (cost=10.50..10.50 rows=25 width=33) (actual time=0.060..0.060 rows=20 loops=1)
        Buckets: 1024  Batches: 1  Memory Usage: 10kB
        Buffers: shared hit=12 read=1
        ->  Seq Scan on customers c  (cost=0.00..10.50 rows=25 width=33) (actual time=0.015..0.045 rows=20 loops=1)
              Filter: (city = 'San Francisco'::text)
              Rows Removed by Filter: 180
              Buffers: shared hit=12 read=1
Planning Time: 0.210 ms
Execution Time: 0.410 ms
```

### Key Metrics to Examine:
1. **`actual time=0.120..0.340`**: First row returned at 0.120ms; all rows returned at 0.340ms.
2. **`rows=8 loops=1`**: The node executed 1 time and produced 8 rows. (If `loops=100`, multiply total time by 100!).
3. **`Buffers: shared hit=18 read=2`**:
   - `shared hit`: 18 pages (144 KB) were found already cached in database RAM (buffer pool).
   - `shared read`: 2 pages (16 KB) had to be physically read from the SSD operating system cache or disk!
4. **`Rows Removed by Filter: 180`**: Table scan read 200 rows, but discarded 180 of them. This indicates a missing index on `city`!

---

## 6. MySQL 8.4 `EXPLAIN ANALYZE` Output

MySQL 8.0.18+ introduced tree-formatted `EXPLAIN ANALYZE`:

```sql
EXPLAIN ANALYZE
SELECT o.order_id, c.first_name
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.status = 'PENDING';
```

Output:
```text
-> Nested loop inner join  (cost=12.50 rows=15) (actual time=0.082..0.215 rows=12 loops=1)
    -> Filter: (o.`status` = 'PENDING')  (cost=5.25 rows=15) (actual time=0.045..0.098 rows=12 loops=1)
        -> Table scan on o  (cost=5.25 rows=50) (actual time=0.040..0.085 rows=50 loops=1)
    -> Single-row index lookup on c using PRIMARY (customer_id=o.customer_id)  (cost=0.45 rows=1) (actual time=0.008..0.008 rows=1 loops=12)
```

---

## 7. Optimizer Statistics & Statistics Stagnation

The planner relies on statistics stored in `pg_statistic` (PostgreSQL) or `mysql.innodb_table_stats` (MySQL).
- If statistics are stale, the optimizer assumes a table has 100 rows when it actually has 10,000,000 rows.
- It chooses a **Nested Loop Join** instead of a **Hash Join**, bringing the entire production database to its knees!

### The Remedy:
```sql
-- PostgreSQL: Force update table statistics
ANALYZE orders;

-- MySQL: Force update index statistics
ANALYZE TABLE orders;
```

---

## 8. Summary Checklist for Senior Engineers
- [ ] If `Rows Removed by Filter` is large, add an index matching the `WHERE` filter predicates.
- [ ] If `Buffers: read` is high, your working set exceeds the buffer pool or random I/O is excessive.
- [ ] Ensure `random_page_cost` is lowered to `1.1` on modern NVMe cloud databases.
- [ ] When using multi-column indexes, verify predicates satisfy the **Leftmost Prefix Rule**.

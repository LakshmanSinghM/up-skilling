# 01. Query Diagnostics, Profiling & Slow Query Telemetry

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Configure and query **`pg_stat_statements`** to pinpoint the top queries consuming database CPU, I/O, and execution time in PostgreSQL.
- Enable and analyze the **MySQL Slow Query Log** and **`sys.statement_analysis`** views.
- Distinguish between **High Aggregate Time** (death by a thousand cuts) and **High Outlier Latency** (slow individual queries).
- Correlate query performance regressions with missing indexes, cache misses, and lock wait times.

---

## 2. PostgreSQL Telemetry: `pg_stat_statements`

`pg_stat_statements` is the single most critical extension for production PostgreSQL observability. It normalizes queries (replacing constants with `$1`, `$2`), aggregating stats across all backend processes:

```ini
# postgresql.conf
shared_preload_libraries = 'pg_stat_statements'
pg_stat_statements.track = all
pg_stat_statements.max = 10000
```

```sql
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;
```

```mermaid
flowchart TD
    App["Java Backend Queries"] --> PG["PostgreSQL Query Executor"]
    PG --> PSS["pg_stat_statements In-Memory Hash Table\n(Normalizes SQL AST, strips parameters)"]
    PSS --> Aggregates["Aggregated Metrics:\n- calls\n- total_exec_time\n- mean_exec_time\n- shared_blks_hit\n- shared_blks_read\n- temp_blks_written"]
```

### Top 5 Queries by Total Execution Time (Overall System Impact)
```sql
SELECT 
    queryid,
    ROUND(total_exec_time::numeric, 2) AS total_time_ms,
    calls,
    ROUND(mean_exec_time::numeric, 2) AS mean_time_ms,
    ROUND((100.0 * shared_blks_hit / NULLIF(shared_blks_hit + shared_blks_read, 0))::numeric, 2) AS cache_hit_pct,
    rows,
    SUBSTR(query, 1, 100) AS query_sample
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT 5;
```

### Top 5 Queries by Disk I/O (Cache Thrashing Queries)
```sql
SELECT 
    queryid,
    calls,
    shared_blks_read, -- 8KB pages read from OS/disk
    shared_blks_hit,  -- 8KB pages read from RAM
    ROUND(mean_exec_time::numeric, 2) AS mean_ms,
    SUBSTR(query, 1, 100) AS query_sample
FROM pg_stat_statements
ORDER BY shared_blks_read DESC
LIMIT 5;
```

---

## 3. MySQL Telemetry: Slow Query Log & Performance Schema

### A. Enabling the Slow Query Log
```ini
# my.cnf
slow_query_log = 1
slow_query_log_file = /var/log/mysql/slow.log
long_query_time = 0.200 # Log any query taking longer than 200 milliseconds
log_queries_not_using_indexes = 1 # Catch queries doing full table scans
```

### B. Analyzing Queries via the `sys` Schema
MySQL 8.0+ provides pre-built analytical views over the `performance_schema`:

```sql
-- Find top 10 queries consuming the most total latency
SELECT 
    query,
    exec_count,
    total_latency,
    max_latency,
    avg_latency,
    rows_examined,
    rows_sent
FROM sys.statement_analysis
ORDER BY total_latency DESC
LIMIT 10;
```

### Key Diagnosis Metrics:
- **`rows_examined / rows_sent` Ratio**:
  - If a query examines 500,000 rows to return only 5 rows, the ratio is $100,000 : 1$.
  - This is an unambiguous signal of a **missing or unselective index**!
  - In a properly indexed query, `rows_examined` should approximate `rows_sent`.

---

## 4. Aggregate Impact vs. Outlier Latency

```mermaid
flowchart LR
    subgraph PatternA["Pattern A: High Volume, Low Individual Latency"]
        Q1["Query: SELECT user FROM sessions WHERE id = ?\n- Mean Latency: 1.5 ms\n- Call Rate: 50,000 QPS\n- Total CPU Time: 75,000 ms/sec!"]
        Q1 --> FixA["Optimization: Redis Caching / Covering Index\nFrees up 60% of total server CPU!"]
    end

    subgraph PatternB["Pattern B: Low Volume, High Individual Latency"]
        Q2["Query: SELECT SUM(amount) FROM ledger WHERE ...\n- Mean Latency: 12,000 ms (12 seconds!)\n- Call Rate: 1 call per hour\n- Total CPU Time: 12,000 ms/hour"]
        Q2 --> FixB["Optimization: Materialized View or Read Replica\nEliminates user timeout without server-wide crisis."]
    end
```

---

## 5. Summary & Daily Diagnostic Playbook
1. Inspect `pg_stat_statements` (PostgreSQL) or `sys.statement_analysis` (MySQL) every morning.
2. Target the top 3 queries by **`total_exec_time`**, not just individual slow queries.
3. Check `shared_blks_read`: if a query reads hundreds of thousands of blocks from disk, add an index or covering index immediately.
4. Verify `rows_examined` vs `rows_sent` in MySQL to detect table scans.

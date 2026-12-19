# Module 23: OLTP, OLAP & Analytical Systems

## 1. Learning Objectives
- Differentiate OLTP and OLAP access patterns, storage layouts, and hardware bottlenecks.
- Understand columnar storage internals (ClickHouse `MergeTree`, dictionary encoding, SIMD vectorization).
- Design zero-impact ETL/ELT pipelines and materialized summary tables without degrading transactional latency.
- Implement Hot vs. Cold data tiering with PostgreSQL partitioning and S3/Parquet archival.

## 2. Prerequisites
- Module 06 (Indexing & Query Execution), Module 18 (Partitioning), Module 22 (CDC & Event Streaming).

## 3. Beginner Explanation
An **OLTP** database (PostgreSQL/MySQL) is optimized to read and update 1–10 rows instantaneously for thousands of concurrent users (e.g., placing an order). An **OLAP** database (ClickHouse/Snowflake) is optimized to scan 500 million rows and compute aggregations (`SUM`, `GROUP BY`, percentiles) across a handful of columns in milliseconds. Running heavy OLAP `GROUP BY` reports on your primary OLTP database wipes out the buffer pool and stalls checkout transactions.

## 4. Row-Oriented vs Column-Oriented Internals

```mermaid
flowchart TB
    subgraph Row["Row Store (PostgreSQL / InnoDB)"]
        R1["Row 1: id=1 | user=99 | amount=49.99 | country=IN"]
        R2["Row 2: id=2 | user=42 | amount=12.50 | country=US"]
    end
    subgraph Col["Column Store (ClickHouse MergeTree)"]
        C1["Column id: [1, 2, ...]"]
        C2["Column amount: [49.99, 12.50, ...]"]
        C3["Column country: [IN, US, ...] -> RLE/LZ4 Compressed"]
    end
```

| Dimension | OLTP (PostgreSQL / MySQL) | OLAP (ClickHouse / Snowflake) |
|-----------|---------------------------|-------------------------------|
| **Storage Layout** | Row-by-row (B+Tree / Heap pages) | Column-by-column blocks (65,536-row granules) |
| **Query Pattern** | Point lookups, short range scans, single-row writes | Full-column aggregations, joins across millions of rows |
| **Compression** | Low (~2x) — mixed data types per page | Very High (5x–20x) — homogeneous values per column (RLE, Delta, ZSTD) |
| **Update / Delete** | Fast in-place or MVCC row versions | Expensive mutations; prefer append-only (`ReplacingMergeTree`) |
| **CPU Execution** | Row-at-a-time volcano model | Vectorized SIMD execution on column arrays |

## 5. ClickHouse vs PostgreSQL Analytical Example

### ClickHouse (`MergeTree` Engine)
```sql
CREATE TABLE order_events_olap (
    event_date Date,
    event_time DateTime64(3),
    tenant_id  UInt32,
    country    LowCardinality(String),
    category   LowCardinality(String),
    amount_usd Decimal(12, 2),
    order_id   UInt64
) ENGINE = MergeTree()
PARTITION BY toYYYYMM(event_date)
ORDER BY (tenant_id, country, event_date, order_id);

-- Scans only 3 columns (country, amount_usd, event_date); skips non-matching granules
SELECT
    country,
    count() AS orders_count,
    sum(amount_usd) AS revenue,
    quantile(0.95)(amount_usd) AS p95_order_value
FROM order_events_olap
WHERE event_date >= today() - 30
GROUP BY country
ORDER BY revenue DESC;
```

### PostgreSQL Materialized Views & Incremental Rollups
When data volume is moderate (< 100M rows) and a dedicated ClickHouse cluster isn't justified, isolate analytics onto a **Read Replica** and maintain pre-aggregated summary tables:

```sql
-- Pre-aggregated daily summary table (incrementally refreshed)
CREATE TABLE daily_sales_summary (
    sales_date DATE NOT NULL,
    country    VARCHAR(8) NOT NULL,
    orders_cnt BIGINT NOT NULL DEFAULT 0,
    revenue    NUMERIC(14, 2) NOT NULL DEFAULT 0,
    PRIMARY KEY (sales_date, country)
);

-- Materialized view (snapshot refresh; CONCURRENTLY avoids blocking readers)
CREATE MATERIALIZED VIEW mv_monthly_country_sales AS
SELECT
    DATE_TRUNC('month', created_at)::DATE AS month_start,
    country,
    COUNT(*) AS total_orders,
    SUM(total) AS total_revenue
FROM orders
GROUP BY 1, 2;

CREATE UNIQUE INDEX idx_mv_monthly_country ON mv_monthly_country_sales (month_start, country);

-- Non-blocking refresh via cron / Spring scheduler
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_monthly_country_sales;
```

## 6. Isolating Analytics & Hot/Cold Tiering
1. **Tier 1 (Read Replica Isolation):** Route BI tools (Metabase, Superset) exclusively to a dedicated analytical replica with higher `work_mem` and relaxed `max_standby_streaming_delay`.
2. **Tier 2 (CDC Streaming — Recommended):** Stream OLTP changes via Kafka/Debezium into ClickHouse or DuckDB/Parquet so OLTP primary never serves analytical queries.
3. **Hot vs. Cold Tiering:** Keep last 90 days in PostgreSQL partitions; export older monthly partitions (`COPY ... TO PROGRAM` or `pg_parquet`) to S3 Parquet and `DROP TABLE orders_2023_01` (instant metadata drop with zero VACUUM bloat).

## 7. Common Mistakes & Best Practices
- **Mistake:** Running `SELECT COUNT(*)` or `GROUP BY` across 50M rows against the OLTP primary during peak traffic—thrashing `shared_buffers` / InnoDB Buffer Pool.
- **Mistake:** Inserting 1 row per transaction into ClickHouse (creates too many parts and throws `Too many parts`). **Best practice:** Batch inserts in chunks of 10,000–100,000 rows or consume from Kafka directly (`Kafka` engine / Kafka Connect sink).

## 8. Interview Questions & Exercises
1. **Q:** Why does a columnar database achieve 10x better compression than PostgreSQL on the exact same dataset?  
   **A:** Adjacent values in a column belong to the same domain (e.g., repeated country codes or monotonic timestamps), enabling Run-Length Encoding, Delta encoding, and dictionary compression.
2. **Q:** What is the difference between ETL and ELT?  
   **A:** ETL transforms data in an external engine (Spark/Flink) before loading into the warehouse; ELT loads raw events directly (e.g., Kafka -> ClickHouse/Snowflake) and runs transformations inside the warehouse using SQL/dbt.
3. **Exercise:** Design a `CREATE MATERIALIZED VIEW` in ClickHouse that auto-aggregates incoming `order_events_olap` rows by `(tenant_id, event_date)` on insert.

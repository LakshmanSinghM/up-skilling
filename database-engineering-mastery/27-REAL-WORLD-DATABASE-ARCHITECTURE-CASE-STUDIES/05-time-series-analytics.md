# Case Study 05: High-Traffic Time-Series & Clickstream Analytics System

## 1. Requirements & Scale
- **Ingestion:** 200,000 events/sec sustained (IoT telemetry, API logs, user clickstreams).
- **Queries:** Real-time alerting dashboards (last 15 min), 30-day funnel metrics, p95/p99 latency per tenant & endpoint.
- **Retention:** 7 days hot, 90 days warm, 2 years cold S3 Parquet.

## 2. Why Standard Row-Store Indexes Collapse Here
Inserting 200,000 random-index rows/sec into a monolithic PostgreSQL B-Tree table causes massive random page writes, WAL amplification, and autovacuum starvation.

**Two Proven Architectures:**
1. **Dedicated Columnar OLAP (ClickHouse — Preferred at > 20k events/sec):** Append-only `MergeTree` batches ingested from Kafka; achieves 10–15x ZSTD compression and sub-second billion-row aggregations.
2. **PostgreSQL + TimescaleDB / Daily Range Partitions (Moderate scale < 20k events/sec):** Keep active partition B-Trees in RAM (`shared_buffers`), and drop expired partitions instantaneously (`DROP TABLE events_2025_01_01`).

## 3. ClickHouse + Rollup Pipeline

```sql
-- Raw events table (TTL auto-drops after 90 days)
CREATE TABLE api_metrics_raw (
    ts          DateTime64(3),
    tenant_id   UInt32,
    endpoint    LowCardinality(String),
    status_code UInt16,
    latency_ms  UInt32
) ENGINE = MergeTree()
PARTITION BY toYYYYMMDD(ts)
ORDER BY (tenant_id, endpoint, ts)
TTL toDateTime(ts) + INTERVAL 90 DAY DELETE;

-- Pre-aggregated 1-minute rollup target table
CREATE TABLE api_metrics_1m (
    minute      DateTime,
    tenant_id   UInt32,
    endpoint    LowCardinality(String),
    req_count   AggregateFunction(count, UInt64),
    p95_state   AggregateFunction(quantile(0.95), UInt32)
) ENGINE = AggregatingMergeTree()
PARTITION BY toYYYYMM(minute)
ORDER BY (tenant_id, endpoint, minute);

-- Materialized View computes incremental 1m summaries automatically on insert
CREATE MATERIALIZED VIEW mv_api_metrics_1m TO api_metrics_1m AS
SELECT
    toStartOfMinute(ts) AS minute,
    tenant_id,
    endpoint,
    countState(toUInt64(1)) AS req_count,
    quantileState(0.95)(latency_ms) AS p95_state
FROM api_metrics_raw
GROUP BY minute, tenant_id, endpoint;

-- Query 30-day p95 in < 10 ms using merged aggregate states!
SELECT
    endpoint,
    countMerge(req_count) AS total_requests,
    quantileMerge(0.95)(p95_state) AS p95_ms
FROM api_metrics_1m
WHERE tenant_id = 101 AND minute >= now() - INTERVAL 30 DAY
GROUP BY endpoint;
```

## 4. PostgreSQL BRIN Index Option (For Append-Only Logs)
If storing append-only timestamps in PostgreSQL, replace bloated B-Trees (gigabytes) with a **BRIN** (Block Range Index — kilobytes):
```sql
CREATE INDEX idx_logs_ts_brin ON audit_logs USING BRIN (created_at) WITH (pages_per_range = 64);
```
BRIN stores only `[min, max]` per 64-page block—ideal when rows arrive chronologically.

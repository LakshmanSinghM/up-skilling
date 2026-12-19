# Module 25: Production Database Operations, Monitoring & Runbooks

## 1. Learning Objectives
- Track the Four Golden Signals of database health using Prometheus (`postgres_exporter`, `mysqld_exporter`) and Grafana.
- Detect and remediate query plan regressions before they trigger outages.
- Execute production maintenance runbooks (concurrent index builds, vacuum alerts, connection spikes).
- Run Point-In-Time Recovery (PITR) and emergency failover playbooks under pressure.

## 2. Prerequisites
- Module 08 (PostgreSQL Deep Dive), Module 09 (MySQL Deep Dive), Module 13 (Security & Backups).

## 3. Critical Metrics & Alert Thresholds

| Metric | Healthy Baseline | Warning Alert | Critical Page |
|--------|-----------------|---------------|---------------|
| **CPU Utilization** | < 60% | > 75% for 5m | > 90% for 2m |
| **Buffer Cache Hit Ratio** | > 99% (OLTP) | < 97% | < 92% |
| **Active Connections %** | < 60% of `max_connections` | > 75% | > 90% (exhaustion imminent) |
| **Replication Lag (Bytes / Sec)** | < 10 MB / < 1s | > 5s | > 30s (stale read risk) |
| **Blocked / Waiting Queries** | 0–2 | > 5 waiting > 2s | > 20 waiting (lock pile-up) |
| **PostgreSQL TXID Age** | < 200M | > 500M | > 1.5B (**Wraparound danger!**) |
| **Disk Free Space** | > 30% | < 20% | < 10% (WAL/binlog crash risk) |

## 4. Essential Live Diagnostic Queries

### PostgreSQL 16+
```sql
-- 1. Buffer Cache Hit Ratio (target > 99%)
SELECT
    SUM(heap_blks_hit) / NULLIF(SUM(heap_blks_hit + heap_blks_read), 0) * 100 AS cache_hit_pct
FROM pg_statio_user_tables;

-- 2. Top 10 Slowest Queries by Total Execution Time (requires pg_stat_statements)
SELECT
    LEFT(query, 90) AS sql_snippet,
    calls,
    ROUND(total_exec_time::NUMERIC, 2) AS total_ms,
    ROUND(mean_exec_time::NUMERIC, 2) AS mean_ms,
    rows
FROM pg_stat_statements
ORDER BY total_exec_time DESC
LIMIT 10;

-- 3. Transaction ID Wraparound Age (must stay well below 2 billion)
SELECT
    datname,
    age(datfrozenxid) AS xid_age,
    ROUND(age(datfrozenxid)::NUMERIC / 2147483647 * 100, 2) AS pct_to_wraparound
FROM pg_database
ORDER BY xid_age DESC;

-- 4. Long-Running Transactions (> 5 minutes — block VACUUM and hold locks!)
SELECT pid, usename, state, NOW() - xact_start AS duration, LEFT(query, 80)
FROM pg_stat_activity
WHERE xact_start IS NOT NULL
  AND NOW() - xact_start > INTERVAL '5 minutes'
ORDER BY duration DESC;
```

### MySQL 8.4 LTS
```sql
-- 1. InnoDB Buffer Pool Hit Ratio
SELECT
    ROUND((1 - (
        (SELECT VARIABLE_VALUE FROM performance_schema.global_status WHERE VARIABLE_NAME = 'Innodb_buffer_pool_reads') /
        NULLIF((SELECT VARIABLE_VALUE FROM performance_schema.global_status WHERE VARIABLE_NAME = 'Innodb_buffer_pool_read_requests'), 0)
    )) * 100, 2) AS buffer_pool_hit_pct;

-- 2. Top 10 Digest Queries by Total Latency
SELECT
    LEFT(DIGEST_TEXT, 90) AS query_pattern,
    COUNT_STAR AS exec_count,
    ROUND(SUM_TIMER_WAIT / 1e9, 2) AS total_ms,
    ROUND(AVG_TIMER_WAIT / 1e9, 2) AS avg_ms
FROM performance_schema.events_statements_summary_by_digest
ORDER BY SUM_TIMER_WAIT DESC
LIMIT 10;

-- 3. Long-Running InnoDB Transactions
SELECT trx_id, trx_state, trx_started, TIMESTAMPDIFF(SECOND, trx_started, NOW()) AS duration_sec, trx_query
FROM information_schema.innodb_trx
WHERE TIMESTAMPDIFF(SECOND, trx_started, NOW()) > 60;
```

## 5. Prometheus Alert Rules (`alerts.yml`)

```yaml
groups:
  - name: database-production-alerts
    rules:
      - alert: PostgresHighConnectionUsage
        expr: sum(pg_stat_activity_count) / pg_settings_max_connections > 0.85
        for: 2m
        labels:
          severity: critical
        annotations:
          summary: "PostgreSQL connection pool > 85% saturated"

      - alert: PostgresReplicationLagHigh
        expr: pg_replication_lag_seconds > 10
        for: 1m
        labels:
          severity: warning
        annotations:
          summary: "Replica lagging > 10 seconds behind primary"

      - alert: PostgresDeadTupleBloat
        expr: pg_stat_user_tables_n_dead_tup > 5000000
        for: 15m
        labels:
          severity: warning
        annotations:
          summary: "Table {{ $labels.relname }} has > 5M dead tuples; check autovacuum"
```

## 6. Incident Response Runbooks

### Runbook A: Sudden CPU Spike to 100% (Query Plan Regression)
1. **Triage:** Query `pg_stat_activity` (or `SHOW FULL PROCESSLIST` in MySQL) grouped by query/state. Identify the repeated query pattern consuming workers.
2. **Inspect Plan:** Run `EXPLAIN (ANALYZE, BUFFERS)` on the offending query. Look for a sudden switch from `Index Scan` to `Seq Scan` (often caused by stale statistics after bulk data loads or a parameter sniffing mismatch).
3. **Mitigate Immediately:**
   - Run `ANALYZE <table_name>;` to refresh planner histograms immediately.
   - If a specific bad PID is starving the system, terminate safely: `SELECT pg_terminate_backend(<pid>);` (or `KILL <thread_id>;` in MySQL).
   - If an index was dropped or missing, build without locking writes: `CREATE INDEX CONCURRENTLY idx_... ON ...`.

### Runbook B: Connection Exhaustion (`FATAL: sorry, too many clients already`)
1. **Triage:** Check `SELECT state, count(*) FROM pg_stat_activity GROUP BY state;` — look for hundreds of `idle in transaction` connections (classic Spring Boot/JPA bug where an external HTTP call runs inside `@Transactional`).
2. **Mitigate:** Set `idle_in_transaction_session_timeout = '30s'` and `statement_timeout = '15s'` as safety guardrails; deploy **PgBouncer** in `transaction` mode.

### Runbook C: Point-In-Time Recovery (PITR) After Accidental `DELETE` without `WHERE`
1. **Stop the bleeding:** Put app in maintenance mode or revoke write permissions on the damaged table immediately.
2. **Restore into a staging/recovery node** (never overwrite primary directly!):
   ```ini
   # postgresql.conf on recovery instance (pgBackRest / WAL-G)
   restore_command = 'wal-g wal-fetch %f %p'
   recovery_target_time = '2025-02-10 14:22:10 UTC'  # 5 seconds BEFORE the bad DELETE
   recovery_target_action = 'promote'
   ```
3. Verify the missing rows in the promoted recovery node, export them (`pg_dump -t damaged_table` or `COPY`), and merge back into production.

## 7. Zero-Downtime Schema Migration Checklist (Flyway / Liquibase)
1. **Never** run `ALTER TABLE ADD COLUMN ... DEFAULT ...` with volatile defaults or rewrite tables under lock in MySQL < 8.0 / old PG.
2. Set `lock_timeout = '2s'` in migration scripts so a blocked DDL fails fast instead of queuing behind a long read and blocking *all* subsequent `SELECT`s behind it!
3. Always use `CREATE INDEX CONCURRENTLY` (PostgreSQL) or `ALGORITHM=INPLACE, LOCK=NONE` (MySQL 8.4).
4. Follow **Expand-and-Contract** for column renames/drops: add new column -> dual-write -> backfill -> switch reads -> drop old column in a later release.

## 8. Exercises
1. Write a PostgreSQL query that groups active connections in `pg_stat_activity` by `(state, wait_event_type, usename)`.
2. Simulate a `lock_timeout` failure: open Transaction A holding `ACCESS SHARE` (`BEGIN; SELECT * FROM orders;`), then in Transaction B run `SET lock_timeout = '2s'; ALTER TABLE orders ADD COLUMN note TEXT;` and observe fast failure instead of infinite blocking.

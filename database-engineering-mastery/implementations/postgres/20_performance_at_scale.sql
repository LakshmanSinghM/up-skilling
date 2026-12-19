-- Module 20: Database Performance at Scale — PostgreSQL 16+ Implementations
-- Exercises: Hot-row counter sharding, Keyset pagination, Dead-tuple diagnostics

-- 1. Hot-Row Counter Sharding
CREATE TABLE IF NOT EXISTS stock_shards (
    product_id BIGINT NOT NULL,
    shard_id   INT NOT NULL CHECK (shard_id >= 0 AND shard_id < 16),
    delta      INT NOT NULL DEFAULT 0,
    PRIMARY KEY (product_id, shard_id)
);

-- Decrement stock across 16 random shards to eliminate single-row lock contention
INSERT INTO stock_shards (product_id, shard_id, delta)
VALUES (1001, FLOOR(RANDOM() * 16)::INT, -1)
ON CONFLICT (product_id, shard_id)
DO UPDATE SET delta = stock_shards.delta + EXCLUDED.delta;

-- Aggregate total delta for product
SELECT product_id, COALESCE(SUM(delta), 0) AS total_delta
FROM stock_shards
WHERE product_id = 1001
GROUP BY product_id;

-- 2. Keyset (Cursor) Pagination vs OFFSET
CREATE TABLE IF NOT EXISTS scale_orders (
    id         BIGSERIAL PRIMARY KEY,
    user_id    BIGINT NOT NULL,
    total      NUMERIC(12, 2) NOT NULL,
    status     VARCHAR(20) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_scale_orders_user_cursor
    ON scale_orders (user_id, created_at DESC, id DESC);

-- Page 1
SELECT id, created_at, total, status
FROM scale_orders
WHERE user_id = 42
ORDER BY created_at DESC, id DESC
LIMIT 20;

-- Page N (using tuple comparison — O(1) index seek, zero OFFSET scan)
SELECT id, created_at, total, status
FROM scale_orders
WHERE user_id = 42
  AND (created_at, id) < ('2025-01-15 10:00:00+00', 50000)
ORDER BY created_at DESC, id DESC
LIMIT 20;

-- 3. Table Bloat & Autovacuum Diagnostics
SELECT
    relname AS table_name,
    n_live_tup,
    n_dead_tup,
    ROUND(n_dead_tup::NUMERIC / NULLIF(n_live_tup + n_dead_tup, 0) * 100, 2) AS dead_pct,
    last_autovacuum,
    last_autoanalyze
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC;

-- 4. Active Lock Contention Inspection
SELECT
    blocked.pid AS blocked_pid,
    LEFT(blocked.query, 80) AS blocked_query,
    blocking.pid AS blocking_pid,
    LEFT(blocking.query, 80) AS blocking_query,
    blocked.wait_event_type,
    blocked.wait_event
FROM pg_stat_activity AS blocked
JOIN pg_stat_activity AS blocking
    ON blocking.pid = ANY(pg_blocking_pids(blocked.pid))
WHERE blocked.wait_event_type = 'Lock';

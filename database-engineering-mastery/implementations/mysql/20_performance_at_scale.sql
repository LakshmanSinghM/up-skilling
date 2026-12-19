-- Module 20: Database Performance at Scale — MySQL 8.4 LTS Implementations
-- Exercises: Hot-row counter sharding, Keyset pagination, Lock contention diagnostics

-- 1. Hot-Row Counter Sharding
CREATE TABLE IF NOT EXISTS stock_shards (
    product_id BIGINT NOT NULL,
    shard_id   INT NOT NULL,
    delta      INT NOT NULL DEFAULT 0,
    PRIMARY KEY (product_id, shard_id)
) ENGINE=InnoDB;

-- Decrement stock across 16 random shards
INSERT INTO stock_shards (product_id, shard_id, delta)
VALUES (1001, FLOOR(RAND() * 16), -1)
ON DUPLICATE KEY UPDATE delta = delta + VALUES(delta);

SELECT product_id, COALESCE(SUM(delta), 0) AS total_delta
FROM stock_shards
WHERE product_id = 1001
GROUP BY product_id;

-- 2. Keyset (Cursor) Pagination vs OFFSET
CREATE TABLE IF NOT EXISTS scale_orders (
    id         BIGINT AUTO_INCREMENT PRIMARY KEY,
    user_id    BIGINT NOT NULL,
    total      DECIMAL(12, 2) NOT NULL,
    status     VARCHAR(20) NOT NULL,
    created_at TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    INDEX idx_scale_orders_user_cursor (user_id, created_at DESC, id DESC)
) ENGINE=InnoDB;

-- Page 1
SELECT id, created_at, total, status
FROM scale_orders
WHERE user_id = 42
ORDER BY created_at DESC, id DESC
LIMIT 20;

-- Page N (row constructor comparison — uses index range scan)
SELECT id, created_at, total, status
FROM scale_orders
WHERE user_id = 42
  AND (created_at, id) < ('2025-01-15 10:00:00.000000', 50000)
ORDER BY created_at DESC, id DESC
LIMIT 20;

-- 3. InnoDB Lock Wait Inspection (MySQL 8.0+ performance_schema)
SELECT
    r.trx_id AS waiting_trx_id,
    LEFT(r.trx_query, 80) AS waiting_query,
    b.trx_id AS blocking_trx_id,
    LEFT(b.trx_query, 80) AS blocking_query
FROM performance_schema.data_lock_waits w
JOIN information_schema.innodb_trx b ON b.trx_id = w.BLOCKING_ENGINE_TRANSACTION_ID
JOIN information_schema.innodb_trx r ON r.trx_id = w.REQUESTING_ENGINE_TRANSACTION_ID;

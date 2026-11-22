-- ============================================================================
-- MODULE 18: DECLARATIVE PARTITIONING (POSTGRESQL 16+)
-- Range Partitioning, Partition Pruning & Zero-Bloat Data Eviction
-- ============================================================================

DROP SCHEMA IF EXISTS mod18_partitioning CASCADE;
CREATE SCHEMA mod18_partitioning;
SET search_path TO mod18_partitioning;

-- 1. Create root partitioned table by Range
CREATE TABLE sales_orders (
    order_id        BIGINT GENERATED ALWAYS AS IDENTITY,
    customer_id     BIGINT NOT NULL,
    order_date      DATE NOT NULL,
    amount          NUMERIC(12, 2) NOT NULL,
    status          VARCHAR(30) NOT NULL,
    PRIMARY KEY (order_id, order_date)
) PARTITION BY RANGE (order_date);

-- 2. Create physical monthly partitions
CREATE TABLE orders_2026_01 PARTITION OF sales_orders
    FOR VALUES FROM ('2026-01-01') TO ('2026-02-01');

CREATE TABLE orders_2026_02 PARTITION OF sales_orders
    FOR VALUES FROM ('2026-02-01') TO ('2026-03-01');

CREATE TABLE orders_2026_03 PARTITION OF sales_orders
    FOR VALUES FROM ('2026-03-01') TO ('2026-04-01');

CREATE TABLE orders_default PARTITION OF sales_orders DEFAULT;

-- 3. Create index on root table (PostgreSQL propagates automatically)
CREATE INDEX idx_sales_orders_customer ON sales_orders(customer_id);

-- 4. Insert test data
INSERT INTO sales_orders (customer_id, order_date, amount, status) VALUES
(101, '2026-01-15', 250.00, 'COMPLETED'),
(102, '2026-02-20', 1450.50, 'COMPLETED'),
(103, '2026-03-10', 99.99, 'PENDING');

-- 5. Demonstrate Partition Pruning
-- Observe in EXPLAIN that ONLY orders_2026_02 is scanned!
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM sales_orders 
WHERE order_date >= '2026-02-01' AND order_date < '2026-03-01';

-- 6. Instant Data Eviction (Zero WAL bloat compared to DELETE)
ALTER TABLE sales_orders DETACH PARTITION orders_2026_01 CONCURRENTLY;
DROP TABLE orders_2026_01;

-- ============================================================================
-- MODULE 18: DECLARATIVE PARTITIONING (MYSQL 8.4 LTS)
-- Range Partitioning, Partition Pruning & EXPLAIN PARTITIONS
-- ============================================================================

DROP DATABASE IF EXISTS mod18_partitioning;
CREATE DATABASE mod18_partitioning CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE mod18_partitioning;

-- 1. Create table with Range Partitioning by Year
CREATE TABLE sales_orders (
    order_id        BIGINT AUTO_INCREMENT,
    customer_id     BIGINT NOT NULL,
    order_year      INT NOT NULL,
    amount          DECIMAL(12, 2) NOT NULL,
    status          VARCHAR(30) NOT NULL,
    PRIMARY KEY (order_id, order_year)
) ENGINE=InnoDB
PARTITION BY RANGE (order_year) (
    PARTITION p2024 VALUES LESS THAN (2025),
    PARTITION p2025 VALUES LESS THAN (2026),
    PARTITION p2026 VALUES LESS THAN (2027),
    PARTITION p_max VALUES LESS THAN MAXVALUE
);

-- 2. Insert test data
INSERT INTO sales_orders (customer_id, order_year, amount, status) VALUES
(101, 2024, 250.00, 'COMPLETED'),
(102, 2025, 1450.50, 'COMPLETED'),
(103, 2026, 99.99, 'PENDING');

-- 3. Verify Partition Pruning via EXPLAIN
-- Observe the 'partitions' column in EXPLAIN output matches only 'p2025'!
EXPLAIN
SELECT * FROM sales_orders 
WHERE order_year = 2025;

-- 4. Instant Partition Drop (Reclaims disk space in milliseconds)
ALTER TABLE sales_orders DROP PARTITION p2024;

-- ============================================================================
-- MODULE 06: INDEXING & QUERY EXECUTION (MYSQL 8.4 LTS)
-- Benchmarking InnoDB Clustered Index, Composite Indexes, Functional Indexes & EXPLAIN ANALYZE
-- ============================================================================

DROP DATABASE IF EXISTS mod06_indexing;
CREATE DATABASE mod06_indexing CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE mod06_indexing;

-- 1. Create table with InnoDB Clustered Index on PRIMARY KEY
CREATE TABLE customers (
    customer_id     BIGINT AUTO_INCREMENT PRIMARY KEY,
    tenant_id       INT NOT NULL,
    email           VARCHAR(255) NOT NULL,
    first_name      VARCHAR(50) NOT NULL,
    last_name       VARCHAR(50) NOT NULL,
    status          VARCHAR(30) NOT NULL,
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    metadata        JSON
) ENGINE=InnoDB;

-- Populate test rows using recursive CTE
INSERT INTO customers (tenant_id, email, first_name, last_name, status, created_at, metadata)
WITH RECURSIVE seq AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM seq WHERE n < 10000
)
SELECT 
    (n % 50) + 1,
    CONCAT('user_', n, '@enterprise.com'),
    CONCAT('First_', n),
    CONCAT('Last_', n),
    CASE 
        WHEN n % 100 = 0 THEN 'PENDING'
        WHEN n % 10 = 0 THEN 'SUSPENDED'
        ELSE 'ACTIVE'
    END,
    DATE_SUB(NOW(), INTERVAL n MINUTE),
    JSON_OBJECT('tier', IF(n % 5 = 0, 'ENTERPRISE', 'STANDARD'), 'login_count', n % 20)
FROM seq;

-- Collect optimizer statistics
ANALYZE TABLE customers;

-- ============================================================================
-- 2. CREATE INDEXES IN MYSQL INNODB
-- ============================================================================

-- A. Composite Index for Leftmost Prefix
CREATE INDEX idx_customers_tenant_status_created 
ON customers(tenant_id, status, created_at DESC);

-- B. Secondary Covering Index (satisfies select first_name, last_name from email)
CREATE INDEX idx_customers_email_covering 
ON customers(email, first_name, last_name);

-- C. Functional / Expression Index (MySQL 8.0+)
CREATE INDEX idx_customers_lower_email 
ON customers((LOWER(email)));

-- ============================================================================
-- 3. PROFILING WITH MYSQL EXPLAIN ANALYZE
-- ============================================================================

-- Query 1: Covering Index (Index-Only Scan)
EXPLAIN ANALYZE
SELECT email, first_name, last_name 
FROM customers 
WHERE email = 'user_5000@enterprise.com';

-- Query 2: Leftmost prefix execution
EXPLAIN ANALYZE
SELECT customer_id, tenant_id, status, created_at
FROM customers
WHERE tenant_id = 5 AND status = 'ACTIVE'
ORDER BY created_at DESC
LIMIT 20;

-- Query 3: Functional index lookup
EXPLAIN ANALYZE
SELECT customer_id, email
FROM customers
WHERE LOWER(email) = 'user_100@enterprise.com';

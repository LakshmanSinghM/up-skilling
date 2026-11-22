-- ============================================================================
-- MODULE 06: INDEXING & QUERY EXECUTION (POSTGRESQL 16+)
-- Benchmarking Index Types, Covering Indexes, Leftmost Prefix, & EXPLAIN ANALYZE
-- ============================================================================

DROP SCHEMA IF EXISTS mod06_indexing CASCADE;
CREATE SCHEMA mod06_indexing;
SET search_path TO mod06_indexing;

-- 1. Create realistic benchmarking table
CREATE TABLE customers (
    customer_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tenant_id       INTEGER NOT NULL,
    email           VARCHAR(255) NOT NULL,
    first_name      VARCHAR(50) NOT NULL,
    last_name       VARCHAR(50) NOT NULL,
    status          VARCHAR(30) NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    metadata        JSONB
);

-- Generate 50,000 synthetic rows
INSERT INTO customers (tenant_id, email, first_name, last_name, status, created_at, metadata)
SELECT
    (g % 50) + 1,
    'user_' || g || '@enterprise.com',
    'First_' || g,
    'Last_' || g,
    CASE 
        WHEN g % 100 = 0 THEN 'PENDING'
        WHEN g % 10 = 0 THEN 'SUSPENDED'
        ELSE 'ACTIVE'
    END,
    CURRENT_TIMESTAMP - (g || ' minutes')::INTERVAL,
    jsonb_build_object('tier', CASE WHEN g % 5 = 0 THEN 'ENTERPRISE' ELSE 'STANDARD' END, 'login_count', g % 20)
FROM generate_series(1, 50000) AS g;

-- Collect planner statistics immediately
ANALYZE customers;

-- ============================================================================
-- 2. CREATE ADVANCED INDEX TYPES
-- ============================================================================

-- A. Composite Index for Leftmost Prefix testing
CREATE INDEX idx_customers_tenant_status_created 
ON customers(tenant_id, status, created_at DESC);

-- B. Covering Index with INCLUDE clause (Index-Only Scan)
CREATE INDEX idx_customers_email_covering 
ON customers(email) 
INCLUDE (first_name, last_name);

-- C. Partial Index on skewed status ('PENDING' is only 1% of the data)
CREATE INDEX idx_customers_pending_partial 
ON customers(tenant_id, created_at) 
WHERE status = 'PENDING';

-- D. Expression Index on lower-case email
CREATE INDEX idx_customers_lower_email 
ON customers(LOWER(email));

-- E. GIN Index on JSONB metadata
CREATE INDEX idx_customers_metadata_gin 
ON customers USING gin(metadata);

-- ============================================================================
-- 3. PROFILING WITH EXPLAIN (ANALYZE, BUFFERS)
-- ============================================================================

-- Query 1: Index-Only Scan verification (Zero Heap Reads)
EXPLAIN (ANALYZE, BUFFERS)
SELECT email, first_name, last_name 
FROM customers 
WHERE email = 'user_25000@enterprise.com';

-- Query 2: Leftmost prefix execution (Hits composite index)
EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, tenant_id, status, created_at
FROM customers
WHERE tenant_id = 5 AND status = 'ACTIVE'
ORDER BY created_at DESC
LIMIT 20;

-- Query 3: Partial Index hit (Scans tiny index instead of 50,000 rows)
EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, tenant_id, created_at
FROM customers
WHERE status = 'PENDING' AND tenant_id = 12;

-- Query 4: GIN index JSONB path search
EXPLAIN (ANALYZE, BUFFERS)
SELECT customer_id, email, metadata
FROM customers
WHERE metadata @> '{"tier": "ENTERPRISE"}';

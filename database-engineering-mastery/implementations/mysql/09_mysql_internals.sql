-- ============================================================================
-- MODULE 09: MYSQL INNODB INTERNALS (MYSQL 8.4 LTS)
-- Inspecting Buffer Pool Stats, Clustered Index, Locking & Performance Schema
-- ============================================================================

DROP DATABASE IF EXISTS mod09_mysql_internals;
CREATE DATABASE mod09_mysql_internals CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE mod09_mysql_internals;

-- ============================================================================
-- 1. INSPECT BUFFER POOL HIT RATIO & MEMORY STRUCTURES
-- ============================================================================

SELECT 
    VARIABLE_NAME, 
    VARIABLE_VALUE 
FROM performance_schema.global_status 
WHERE VARIABLE_NAME IN (
    'Innodb_buffer_pool_read_requests', -- Logical reads from RAM
    'Innodb_buffer_pool_reads',         -- Physical reads from disk
    'Innodb_buffer_pool_pages_total',
    'Innodb_buffer_pool_pages_free',
    'Innodb_buffer_pool_pages_dirty'
);

-- Buffer Pool Hit Ratio Calculation:
-- Formula: 100 * (1 - (Innodb_buffer_pool_reads / Innodb_buffer_pool_read_requests))

-- ============================================================================
-- 2. CLUSTERED INDEX VS SECONDARY INDEX STRUCTURE
-- ============================================================================

CREATE TABLE accounts (
    account_id  BIGINT AUTO_INCREMENT PRIMARY KEY, -- Clustered Index
    email       VARCHAR(255) NOT NULL,              -- Secondary Index
    balance     DECIMAL(14, 2) NOT NULL,
    status      VARCHAR(32) NOT NULL,
    INDEX idx_accounts_email (email)
) ENGINE=InnoDB;

INSERT INTO accounts (email, balance, status) VALUES
('alice@domain.com', 5000.00, 'ACTIVE'),
('bob@domain.com', 2500.00, 'ACTIVE'),
('charlie@domain.com', 750.00, 'SUSPENDED');

-- Query 1: Clustered Index Seek (Direct Leaf Lookup - 1 Hop)
EXPLAIN FORMAT=TREE
SELECT * FROM accounts WHERE account_id = 1;

-- Query 2: Secondary Index Double Seek (Index -> PK -> Clustered Leaf - 2 Hops)
EXPLAIN FORMAT=TREE
SELECT balance FROM accounts WHERE email = 'alice@domain.com';

-- Query 3: Secondary Index Covering Seek (Zero Clustered Leaf Hops)
EXPLAIN FORMAT=TREE
SELECT account_id, email FROM accounts WHERE email = 'alice@domain.com';

-- ============================================================================
-- 3. INSPECTING ACTIVE INNODB TRANSACTIONS & LOCKS
-- ============================================================================

-- View active InnoDB transactions
SELECT 
    trx_id,
    trx_state,
    trx_started,
    trx_rows_locked,
    trx_rows_modified,
    trx_isolation_level
FROM information_schema.INNODB_TRX;

-- Inspect locked records in performance_schema
SELECT 
    ENGINE_TRANSACTION_ID,
    OBJECT_SCHEMA,
    OBJECT_NAME,
    INDEX_NAME,
    LOCK_TYPE,
    LOCK_MODE,
    LOCK_STATUS,
    LOCK_DATA
FROM performance_schema.data_locks;

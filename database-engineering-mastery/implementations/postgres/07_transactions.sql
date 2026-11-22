-- ============================================================================
-- MODULE 07: TRANSACTIONS & CONCURRENCY CONTROL (POSTGRESQL 16+)
-- Demonstrating ACID, Savepoints, MVCC Tuple Inspection, FOR UPDATE SKIP LOCKED
-- ============================================================================

DROP SCHEMA IF EXISTS mod07_transactions CASCADE;
CREATE SCHEMA mod07_transactions;
SET search_path TO mod07_transactions;

-- ============================================================================
-- 1. SETUP BANKING LEDGER
-- ============================================================================

CREATE TABLE accounts (
    account_id  BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    owner_name  VARCHAR(100) NOT NULL,
    balance     NUMERIC(14, 2) NOT NULL CHECK (balance >= 0),
    version     BIGINT NOT NULL DEFAULT 0
);

INSERT INTO accounts (owner_name, balance) VALUES
('Alice Henderson', 1000.00),
('Bob Montgomery', 500.00);

-- ============================================================================
-- 2. SAVEPOINT & PARTIAL ROLLBACK DEMONSTRATION
-- ============================================================================

BEGIN;

UPDATE accounts SET balance = balance - 100.00 WHERE account_id = 1;

-- Establish a savepoint
SAVEPOINT sp_promotion;

-- Attempt an unverified fee or credit
UPDATE accounts SET balance = balance + 25.00 WHERE account_id = 1;

-- Rollback the second update while preserving the first
ROLLBACK TO SAVEPOINT sp_promotion;

RELEASE SAVEPOINT sp_promotion;
COMMIT;

-- Verify balance is 900.00
SELECT * FROM accounts WHERE account_id = 1;

-- ============================================================================
-- 3. INSPECTING POSTGRESQL MVCC TUPLE SYSTEM HEADERS (xmin, xmax, ctid)
-- ============================================================================

SELECT 
    ctid, 
    xmin, 
    xmax, 
    account_id, 
    owner_name, 
    balance 
FROM accounts;

-- Execute an update to observe new ctid and updated xmin/xmax
UPDATE accounts SET balance = 850.00 WHERE account_id = 1;

-- Re-inspect to see new tuple version in the heap
SELECT 
    ctid, 
    xmin, 
    xmax, 
    account_id, 
    balance 
FROM accounts;

-- ============================================================================
-- 4. HIGH-THROUGHPUT QUEUE PATTERN: FOR UPDATE SKIP LOCKED
-- ============================================================================

CREATE TABLE transaction_queue (
    job_id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    account_id      BIGINT NOT NULL REFERENCES accounts(account_id),
    amount          NUMERIC(12, 2) NOT NULL,
    status          VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO transaction_queue (account_id, amount) VALUES
(1, 10.00), (1, 20.00), (2, 50.00), (2, 100.00), (1, 15.00);

-- Worker 1 pulls 2 jobs concurrently without blocking Worker 2
BEGIN;
SELECT job_id, account_id, amount
FROM transaction_queue
WHERE status = 'PENDING'
ORDER BY job_id ASC
LIMIT 2
FOR UPDATE SKIP LOCKED;

-- Simulate job execution & status transition
UPDATE transaction_queue 
SET status = 'PROCESSED' 
WHERE job_id IN (1, 2);

COMMIT;

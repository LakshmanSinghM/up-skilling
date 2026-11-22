-- ============================================================================
-- MODULE 07: TRANSACTIONS & CONCURRENCY CONTROL (MYSQL 8.4 LTS)
-- Demonstrating ACID, Savepoints, FOR UPDATE SKIP LOCKED & InnoDB Locking
-- ============================================================================

DROP DATABASE IF EXISTS mod07_transactions;
CREATE DATABASE mod07_transactions CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE mod07_transactions;

-- ============================================================================
-- 1. SETUP BANKING LEDGER
-- ============================================================================

CREATE TABLE accounts (
    account_id  BIGINT AUTO_INCREMENT PRIMARY KEY,
    owner_name  VARCHAR(100) NOT NULL,
    balance     DECIMAL(14, 2) NOT NULL CHECK (balance >= 0),
    version     BIGINT NOT NULL DEFAULT 0
) ENGINE=InnoDB;

INSERT INTO accounts (owner_name, balance) VALUES
('Alice Henderson', 1000.00),
('Bob Montgomery', 500.00);

-- ============================================================================
-- 2. SAVEPOINT & PARTIAL ROLLBACK DEMONSTRATION
-- ============================================================================

START TRANSACTION;

UPDATE accounts SET balance = balance - 100.00 WHERE account_id = 1;

-- Establish Savepoint
SAVEPOINT sp_promotion;

UPDATE accounts SET balance = balance + 25.00 WHERE account_id = 1;

-- Rollback the second update while preserving the first
ROLLBACK TO SAVEPOINT sp_promotion;

RELEASE SAVEPOINT sp_promotion;
COMMIT;

-- Verify balance is 900.00
SELECT * FROM accounts WHERE account_id = 1;

-- ============================================================================
-- 3. QUEUE PATTERN: SELECT ... FOR UPDATE SKIP LOCKED
-- ============================================================================

CREATE TABLE transaction_queue (
    job_id          BIGINT AUTO_INCREMENT PRIMARY KEY,
    account_id      BIGINT NOT NULL,
    amount          DECIMAL(12, 2) NOT NULL,
    status          VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_queue_account FOREIGN KEY (account_id) REFERENCES accounts(account_id)
) ENGINE=InnoDB;

INSERT INTO transaction_queue (account_id, amount) VALUES
(1, 10.00), (1, 20.00), (2, 50.00), (2, 100.00), (1, 15.00);

-- Worker 1 grabs the first 2 unlocked pending tasks
START TRANSACTION;

SELECT job_id, account_id, amount
FROM transaction_queue
WHERE status = 'PENDING'
ORDER BY job_id ASC
LIMIT 2
FOR UPDATE SKIP LOCKED;

-- Mark completed
UPDATE transaction_queue 
SET status = 'PROCESSED' 
WHERE job_id IN (1, 2);

COMMIT;

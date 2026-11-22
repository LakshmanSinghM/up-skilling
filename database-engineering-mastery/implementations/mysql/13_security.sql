-- ============================================================================
-- MODULE 13: DATABASE SECURITY & OPERATIONS (MYSQL 8.4 LTS)
-- Role-Based Access Control (RBAC), Least Privilege & User Privileges
-- ============================================================================

DROP DATABASE IF EXISTS mod13_security;
CREATE DATABASE mod13_security CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE mod13_security;

-- 1. Create table
CREATE TABLE customer_records (
    record_id   BIGINT AUTO_INCREMENT PRIMARY KEY,
    full_name   VARCHAR(100) NOT NULL,
    ssn_hash    CHAR(64) NOT NULL,
    email       VARCHAR(255) NOT NULL
) ENGINE=InnoDB;

INSERT INTO customer_records (full_name, ssn_hash, email) VALUES
('David Miller', SHA2('123-45-6789', 256), 'david.miller@example.com'),
('Sarah Connor', SHA2('987-65-4321', 256), 'sarah.connor@example.com');

-- 2. Create RBAC Roles in MySQL 8.0+
CREATE ROLE IF NOT EXISTS 'app_readwrite_role';
CREATE ROLE IF NOT EXISTS 'app_readonly_role';

-- Grant DML privileges to roles
GRANT SELECT, INSERT, UPDATE, DELETE ON mod13_security.* TO 'app_readwrite_role';
GRANT SELECT ON mod13_security.* TO 'app_readonly_role';

-- 3. Create dedicated microservice users and assign roles
CREATE USER IF NOT EXISTS 'svc_orders_app'@'%' IDENTIFIED BY 'Ord3r_Svc_P@ss_2026';
CREATE USER IF NOT EXISTS 'svc_bi_reporting'@'%' IDENTIFIED BY 'Rep0rt_Bi_P@ss_2026';

GRANT 'app_readwrite_role' TO 'svc_orders_app'@'%';
GRANT 'app_readonly_role' TO 'svc_bi_reporting'@'%';

-- Set default roles for users
SET DEFAULT ROLE 'app_readwrite_role' TO 'svc_orders_app'@'%';
SET DEFAULT ROLE 'app_readonly_role' TO 'svc_bi_reporting'@'%';

-- Flush privileges to confirm
FLUSH PRIVILEGES;

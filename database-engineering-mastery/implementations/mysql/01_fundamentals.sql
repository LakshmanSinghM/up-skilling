-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 01 - FUNDAMENTALS (MYSQL 8.4 LTS / 8.0)
-- ==============================================================================

-- 1. Database Creation
CREATE DATABASE IF NOT EXISTS sales_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE DATABASE IF NOT EXISTS billing_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

USE sales_db;

-- 2. Clean table creation with strict constraints
DROP TABLE IF EXISTS billing_db.invoices;
DROP TABLE IF EXISTS sales_db.customers;
DROP TABLE IF EXISTS sales_db.products;

CREATE TABLE sales_db.customers (
    customer_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    company_name VARCHAR(150) NOT NULL,
    tax_identifier VARCHAR(50) NOT NULL,
    email VARCHAR(255) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT uq_customer_tax UNIQUE (tax_identifier),
    CONSTRAINT uq_customer_email UNIQUE (email),
    CONSTRAINT chk_email_valid CHECK (email REGEXP '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}$')
) ENGINE=InnoDB;

CREATE TABLE billing_db.invoices (
    invoice_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    invoice_number VARCHAR(50) NOT NULL,
    subtotal_amount DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
    tax_amount DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
    total_amount DECIMAL(12, 2) NOT NULL DEFAULT 0.00,
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
    issued_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT uq_invoice_number UNIQUE (invoice_number),
    CONSTRAINT fk_invoice_customer FOREIGN KEY (customer_id) 
        REFERENCES sales_db.customers (customer_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_status_valid CHECK (status IN ('DRAFT', 'ISSUED', 'PAID', 'VOID', 'OVERDUE')),
    CONSTRAINT chk_amounts_valid CHECK (total_amount = subtotal_amount + tax_amount),
    CONSTRAINT chk_subtotal_positive CHECK (subtotal_amount >= 0.00)
) ENGINE=InnoDB;

-- 3. Data Types & Null Semantics Table
CREATE TABLE sales_db.products (
    product_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    sku VARCHAR(30) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    unit_price DECIMAL(10, 2) NOT NULL,
    stock_quantity INT NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    metadata JSON,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT chk_price_positive CHECK (unit_price >= 0.00),
    CONSTRAINT chk_stock_non_negative CHECK (stock_quantity >= 0)
) ENGINE=InnoDB;

-- 4. Sample Data Ingestion
INSERT INTO sales_db.customers (company_name, tax_identifier, email)
VALUES 
    ('Acme Corporation', 'US-EIN-123456789', 'billing@acme.com'),
    ('Globex Global', 'US-EIN-987654321', 'accounts@globex.org');

INSERT INTO billing_db.invoices (customer_id, invoice_number, subtotal_amount, tax_amount, total_amount, status)
VALUES 
    (1, 'INV-2026-0001', 1000.00, 100.00, 1100.00, 'PAID'),
    (1, 'INV-2026-0002', 2500.00, 250.00, 2750.00, 'ISSUED'),
    (2, 'INV-2026-0003', 450.00, 45.00, 495.00, 'DRAFT');

INSERT INTO sales_db.products (sku, title, description, unit_price, stock_quantity, metadata)
VALUES 
    ('SKU-SRV-01', 'Cloud Database Engine', 'Managed enterprise MySQL instance', 249.99, 100, '{"tier": "enterprise", "vcpus": 8}'),
    ('SKU-LIC-01', 'Developer License', NULL, 99.00, 500, '{"type": "subscription"}');

-- 5. Diagnostic Queries & Inspection
-- Verify Three-Valued Logic
SELECT 
    product_id, sku, description,
    (description = NULL) AS bad_null_check,
    (description IS NULL) AS good_null_check
FROM sales_db.products;

-- Cross-database join across schemas
SELECT 
    c.company_name,
    i.invoice_number,
    i.total_amount,
    i.status
FROM sales_db.customers c
INNER JOIN billing_db.invoices i ON c.customer_id = i.customer_id;

-- Inspect active threads
SHOW PROCESSLIST;

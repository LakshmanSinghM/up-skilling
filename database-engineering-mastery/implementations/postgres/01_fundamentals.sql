-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 01 - FUNDAMENTALS (POSTGRESQL 16+)
-- ==============================================================================

-- 1. Database & Schema Initialization
CREATE SCHEMA IF NOT EXISTS sales;
CREATE SCHEMA IF NOT EXISTS billing;

-- 2. Clean table creation with strict constraints
DROP TABLE IF EXISTS billing.invoices;
DROP TABLE IF EXISTS sales.customers;
DROP TABLE IF EXISTS products;

CREATE TABLE sales.customers (
    customer_id BIGSERIAL PRIMARY KEY,
    company_name VARCHAR(150) NOT NULL,
    tax_identifier VARCHAR(50) NOT NULL,
    email VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT uq_customer_tax UNIQUE (tax_identifier),
    CONSTRAINT uq_customer_email UNIQUE (email),
    CONSTRAINT chk_email_valid CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
);

CREATE TABLE billing.invoices (
    invoice_id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    invoice_number VARCHAR(50) NOT NULL UNIQUE,
    subtotal_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    tax_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    total_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
    issued_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT fk_invoice_customer FOREIGN KEY (customer_id) 
        REFERENCES sales.customers (customer_id) 
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_status_valid CHECK (status IN ('DRAFT', 'ISSUED', 'PAID', 'VOID', 'OVERDUE')),
    CONSTRAINT chk_amounts_valid CHECK (total_amount = subtotal_amount + tax_amount),
    CONSTRAINT chk_subtotal_positive CHECK (subtotal_amount >= 0.00)
);

-- 3. Demonstration of Data Types & Null Semantics
CREATE TABLE products (
    product_id BIGSERIAL PRIMARY KEY,
    sku VARCHAR(30) NOT NULL UNIQUE,
    title VARCHAR(200) NOT NULL,
    description TEXT,
    unit_price NUMERIC(10, 2) NOT NULL,
    stock_quantity INT NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    metadata JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT chk_price_positive CHECK (unit_price >= 0.00),
    CONSTRAINT chk_stock_non_negative CHECK (stock_quantity >= 0)
);

-- 4. Sample Data Ingestion
INSERT INTO sales.customers (company_name, tax_identifier, email)
VALUES 
    ('Acme Corporation', 'US-EIN-123456789', 'billing@acme.com'),
    ('Globex Global', 'US-EIN-987654321', 'accounts@globex.org');

INSERT INTO billing.invoices (customer_id, invoice_number, subtotal_amount, tax_amount, total_amount, status)
VALUES 
    (1, 'INV-2026-0001', 1000.00, 100.00, 1100.00, 'PAID'),
    (1, 'INV-2026-0002', 2500.00, 250.00, 2750.00, 'ISSUED'),
    (2, 'INV-2026-0003', 450.00, 45.00, 495.00, 'DRAFT');

INSERT INTO products (sku, title, description, unit_price, stock_quantity, metadata)
VALUES 
    ('SKU-SRV-01', 'Cloud Database Engine', 'Managed enterprise PostgreSQL instance', 249.99, 100, '{"tier": "enterprise", "vcpus": 8}'),
    ('SKU-LIC-01', 'Developer License', NULL, 99.00, 500, '{"type": "subscription"}');

-- 5. Diagnostic Queries & Inspection
-- Verify Three-Valued Logic
SELECT 
    product_id, sku, description,
    (description = NULL) AS bad_null_check,
    (description IS NULL) AS good_null_check
FROM products;

-- Inspect physical ctid tuple pointers
SELECT ctid, customer_id, company_name FROM sales.customers;

-- Inspect active connection states
SELECT pid, usename, client_addr, state, query 
FROM pg_stat_activity 
WHERE datname = current_database();

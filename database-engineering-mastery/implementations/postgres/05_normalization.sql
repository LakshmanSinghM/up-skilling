-- ============================================================================
-- MODULE 05: NORMALIZATION & DATA MODELING (POSTGRESQL 16+)
-- Demonstrating Normalization Decomposition (UNF -> 1NF -> 2NF -> 3NF -> BCNF)
-- and Strategic Production Denormalization Patterns
-- ============================================================================

DROP SCHEMA IF EXISTS mod05_normalization CASCADE;
CREATE SCHEMA mod05_normalization;
SET search_path TO mod05_normalization;

-- ============================================================================
-- 1. DECOMPOSITION FROM UNNORMALIZED TO 3NF / BCNF
-- ============================================================================

-- Customers entity (Eliminates transitive dependency customer_id -> customer_city)
CREATE TABLE customers (
    customer_id     BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    first_name      VARCHAR(50) NOT NULL,
    last_name       VARCHAR(50) NOT NULL,
    email           VARCHAR(255) NOT NULL UNIQUE,
    city            VARCHAR(100) NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Products catalog (Eliminates partial dependency item_sku -> product_name, unit_price)
CREATE TABLE products (
    product_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sku             VARCHAR(50) NOT NULL UNIQUE,
    name            VARCHAR(150) NOT NULL,
    unit_price      NUMERIC(12, 2) NOT NULL CHECK (unit_price >= 0),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE
);

-- Orders table (Relies strictly on Primary Key order_id)
CREATE TABLE orders (
    order_id        BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id     BIGINT NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    order_date      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status          VARCHAR(30) NOT NULL DEFAULT 'PENDING'
);
CREATE INDEX idx_orders_customer ON orders(customer_id);

-- Order Items (Eliminates repeating groups 1NF; 2NF composite PK with dependent qty & snapshot price)
CREATE TABLE order_items (
    order_id        BIGINT NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id      BIGINT NOT NULL REFERENCES products(product_id) ON DELETE RESTRICT,
    quantity        INTEGER NOT NULL CHECK (quantity > 0),
    historical_price NUMERIC(12, 2) NOT NULL CHECK (historical_price >= 0),
    PRIMARY KEY (order_id, product_id)
);
CREATE INDEX idx_order_items_product ON order_items(product_id);

-- ============================================================================
-- 2. ENTERPRISE DENORMALIZATION PATTERNS
-- Pattern A: Precomputed Aggregate Counters (Avoids expensive COUNT/SUM at high QPS)
-- ============================================================================

CREATE TABLE order_summary_denorm (
    order_id        BIGINT PRIMARY KEY REFERENCES orders(order_id) ON DELETE CASCADE,
    customer_id     BIGINT NOT NULL,
    item_count      INTEGER NOT NULL DEFAULT 0,
    subtotal_amount NUMERIC(14, 2) NOT NULL DEFAULT 0.00,
    last_updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Trigger to maintain aggregate consistency in Real Time
CREATE OR REPLACE FUNCTION trg_sync_order_summary()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO order_summary_denorm (order_id, customer_id, item_count, subtotal_amount, last_updated_at)
        SELECT 
            NEW.order_id,
            o.customer_id,
            NEW.quantity,
            (NEW.quantity * NEW.historical_price),
            CURRENT_TIMESTAMP
        FROM orders o WHERE o.order_id = NEW.order_id
        ON CONFLICT (order_id) DO UPDATE SET
            item_count = order_summary_denorm.item_count + EXCLUDED.item_count,
            subtotal_amount = order_summary_denorm.subtotal_amount + EXCLUDED.subtotal_amount,
            last_updated_at = CURRENT_TIMESTAMP;
    ELSIF TG_OP = 'DELETE' THEN
        UPDATE order_summary_denorm
        SET item_count = item_count - OLD.quantity,
            subtotal_amount = subtotal_amount - (OLD.quantity * OLD.historical_price),
            last_updated_at = CURRENT_TIMESTAMP
        WHERE order_id = OLD.order_id;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER order_items_summary_sync
AFTER INSERT OR DELETE ON order_items
FOR EACH ROW
EXECUTE FUNCTION trg_sync_order_summary();

-- ============================================================================
-- 3. SEED TEST DATA
-- ============================================================================

INSERT INTO customers (first_name, last_name, email, city) VALUES
('Alexander', 'Wright', 'alex.wright@example.com', 'San Francisco'),
('Samantha', 'Reed', 'samantha.reed@example.com', 'New York');

INSERT INTO products (sku, name, unit_price) VALUES
('TECH-M2-001', 'Apple MacBook Pro M3', 1999.00),
('ACC-USBC-002', 'USB-C Fast Charger 100W', 49.99),
('PER-MOU-003', 'Logitech MX Master 3S', 99.50);

INSERT INTO orders (customer_id, status) VALUES (1, 'CONFIRMED');

INSERT INTO order_items (order_id, product_id, quantity, historical_price) VALUES
(1, 1, 1, 1999.00),
(1, 2, 2, 49.99);

-- ============================================================================
-- 4. VERIFICATION & QUERY COMPARISON
-- ============================================================================

-- Query 1: Normalized 4-table join
SELECT 
    c.first_name || ' ' || c.last_name AS customer,
    c.city,
    o.order_id,
    p.name AS product_name,
    oi.quantity,
    oi.historical_price,
    (oi.quantity * oi.historical_price) AS line_total
FROM customers c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
JOIN products p ON oi.product_id = p.product_id
WHERE o.order_id = 1;

-- Query 2: Denormalized summary seek (Sub-millisecond latency)
SELECT * FROM order_summary_denorm WHERE order_id = 1;

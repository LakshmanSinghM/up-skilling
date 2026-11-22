-- ============================================================================
-- MODULE 05: NORMALIZATION & DATA MODELING (MYSQL 8.4 LTS)
-- Demonstrating Normalization Decomposition (UNF -> 1NF -> 2NF -> 3NF -> BCNF)
-- and Strategic Production Denormalization Patterns
-- ============================================================================

DROP DATABASE IF EXISTS mod05_normalization;
CREATE DATABASE mod05_normalization CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE mod05_normalization;

-- ============================================================================
-- 1. 3NF / BCNF NORMALIZED SCHEMA
-- ============================================================================

CREATE TABLE customers (
    customer_id     BIGINT AUTO_INCREMENT PRIMARY KEY,
    first_name      VARCHAR(50) NOT NULL,
    last_name       VARCHAR(50) NOT NULL,
    email           VARCHAR(255) NOT NULL UNIQUE,
    city            VARCHAR(100) NOT NULL,
    created_at      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE products (
    product_id      BIGINT AUTO_INCREMENT PRIMARY KEY,
    sku             VARCHAR(50) NOT NULL UNIQUE,
    name            VARCHAR(150) NOT NULL,
    unit_price      DECIMAL(12, 2) NOT NULL CHECK (unit_price >= 0),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB;

CREATE TABLE orders (
    order_id        BIGINT AUTO_INCREMENT PRIMARY KEY,
    customer_id     BIGINT NOT NULL,
    order_date      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status          VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) 
        REFERENCES customers(customer_id) ON DELETE RESTRICT
) ENGINE=InnoDB;
CREATE INDEX idx_orders_customer ON orders(customer_id);

CREATE TABLE order_items (
    order_id        BIGINT NOT NULL,
    product_id      BIGINT NOT NULL,
    quantity        INT NOT NULL CHECK (quantity > 0),
    historical_price DECIMAL(12, 2) NOT NULL CHECK (historical_price >= 0),
    PRIMARY KEY (order_id, product_id),
    CONSTRAINT fk_items_order FOREIGN KEY (order_id) 
        REFERENCES orders(order_id) ON DELETE CASCADE,
    CONSTRAINT fk_items_product FOREIGN KEY (product_id) 
        REFERENCES products(product_id) ON DELETE RESTRICT
) ENGINE=InnoDB;
CREATE INDEX idx_order_items_product ON order_items(product_id);

-- ============================================================================
-- 2. ENTERPRISE DENORMALIZATION PATTERNS
-- Precomputed Aggregate Counters Table
-- ============================================================================

CREATE TABLE order_summary_denorm (
    order_id        BIGINT PRIMARY KEY,
    customer_id     BIGINT NOT NULL,
    item_count      INT NOT NULL DEFAULT 0,
    subtotal_amount DECIMAL(14, 2) NOT NULL DEFAULT 0.00,
    last_updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_summary_order FOREIGN KEY (order_id) 
        REFERENCES orders(order_id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Triggers in MySQL to maintain summary state
DELIMITER $$

CREATE TRIGGER trg_order_items_after_insert
AFTER INSERT ON order_items
FOR EACH ROW
BEGIN
    INSERT INTO order_summary_denorm (order_id, customer_id, item_count, subtotal_amount, last_updated_at)
    SELECT 
        NEW.order_id,
        o.customer_id,
        NEW.quantity,
        (NEW.quantity * NEW.historical_price),
        NOW()
    FROM orders o WHERE o.order_id = NEW.order_id
    ON DUPLICATE KEY UPDATE
        item_count = item_count + NEW.quantity,
        subtotal_amount = subtotal_amount + (NEW.quantity * NEW.historical_price),
        last_updated_at = NOW();
END$$

CREATE TRIGGER trg_order_items_after_delete
AFTER DELETE ON order_items
FOR EACH ROW
BEGIN
    UPDATE order_summary_denorm
    SET item_count = item_count - OLD.quantity,
        subtotal_amount = subtotal_amount - (OLD.quantity * OLD.historical_price),
        last_updated_at = NOW()
    WHERE order_id = OLD.order_id;
END$$

DELIMITER ;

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
-- 4. READ VERIFICATION
-- ============================================================================

SELECT 
    CONCAT(c.first_name, ' ', c.last_name) AS customer,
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

SELECT * FROM order_summary_denorm WHERE order_id = 1;

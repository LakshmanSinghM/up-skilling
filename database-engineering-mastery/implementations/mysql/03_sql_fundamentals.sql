-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 03 - SQL FUNDAMENTALS (MYSQL 8.4 LTS / 8.0)
-- ==============================================================================

USE fundamentals_db;

DROP TABLE IF EXISTS e_commerce_orders;

CREATE TABLE e_commerce_orders (
    order_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    subtotal DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    discount_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    tax_amount DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

INSERT INTO e_commerce_orders (customer_id, subtotal, discount_amount, tax_amount, status)
VALUES 
    (101, 150.00, 15.00, 13.50, 'PAID'),
    (101, 200.00, 0.00, 18.00, 'PAID'),
    (101, 80.00, 10.00, 7.20, 'PAID'),
    (102, 500.00, 50.00, 45.00, 'PAID'),
    (102, 120.00, 0.00, 10.80, 'CANCELLED'),
    (103, 300.00, 0.00, 27.00, 'PAID');

-- 1. Conditional Aggregation in MySQL (CASE WHEN)
SELECT 
    customer_id,
    COUNT(order_id) AS total_orders,
    COUNT(CASE WHEN status = 'PAID' THEN 1 END) AS paid_orders,
    COUNT(CASE WHEN status = 'CANCELLED' THEN 1 END) AS cancelled_orders,
    SUM(subtotal + tax_amount) AS gross_revenue,
    CAST(
        SUM(discount_amount) / 
        NULLIF(SUM(subtotal + discount_amount), 0.00) * 100.00
    AS DECIMAL(5, 2)) AS effective_discount_pct
FROM e_commerce_orders
GROUP BY customer_id
HAVING paid_orders >= 1
ORDER BY gross_revenue DESC;

-- 2. NULL Functions in MySQL
SELECT 
    COALESCE(NULL, NULL, 'Default Fallback') AS coalesce_result,
    100.00 / NULLIF(0, 0) AS safe_division_result,
    (NULL <=> NULL) AS null_safe_equal;

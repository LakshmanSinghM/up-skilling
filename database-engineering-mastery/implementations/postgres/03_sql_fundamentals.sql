-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 03 - SQL FUNDAMENTALS (POSTGRESQL 16+)
-- ==============================================================================

DROP TABLE IF EXISTS e_commerce_orders;

CREATE TABLE e_commerce_orders (
    order_id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    subtotal NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    discount_amount NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    tax_amount NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    status VARCHAR(30) NOT NULL DEFAULT 'PENDING',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO e_commerce_orders (customer_id, subtotal, discount_amount, tax_amount, status)
VALUES 
    (101, 150.00, 15.00, 13.50, 'PAID'),
    (101, 200.00, 0.00, 18.00, 'PAID'),
    (101, 80.00, 10.00, 7.20, 'PAID'),
    (102, 500.00, 50.00, 45.00, 'PAID'),
    (102, 120.00, 0.00, 10.80, 'CANCELLED'),
    (103, 300.00, 0.00, 27.00, 'PAID');

-- 1. Logical Execution Order & Filtered Aggregates
SELECT 
    customer_id,
    COUNT(order_id) AS total_orders,
    COUNT(*) FILTER (WHERE status = 'PAID') AS paid_orders,
    COUNT(*) FILTER (WHERE status = 'CANCELLED') AS cancelled_orders,
    SUM(subtotal + tax_amount) AS gross_revenue,
    (
        SUM(discount_amount) / 
        NULLIF(SUM(subtotal + discount_amount), 0.00) * 100.00
    )::NUMERIC(5, 2) AS effective_discount_pct
FROM e_commerce_orders
GROUP BY customer_id
HAVING COUNT(*) FILTER (WHERE status = 'PAID') >= 1
ORDER BY gross_revenue DESC;

-- 2. NULL Functions & Edge Cases
SELECT 
    COALESCE(NULL, NULL, 'Default Fallback') AS coalesce_result,
    100.00 / NULLIF(0, 0) AS safe_division_result,
    (NULL IS NOT DISTINCT FROM NULL) AS null_safe_equal;

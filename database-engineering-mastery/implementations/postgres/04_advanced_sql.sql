-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 04 - ADVANCED SQL (POSTGRESQL 16+)
-- ==============================================================================

DROP TABLE IF EXISTS monthly_revenue;
CREATE TABLE monthly_revenue (
    sale_year INT NOT NULL,
    sale_month INT NOT NULL,
    revenue NUMERIC(12, 2) NOT NULL,
    PRIMARY KEY (sale_year, sale_month)
);

INSERT INTO monthly_revenue (sale_year, sale_month, revenue)
VALUES 
    (2025, 10, 45000.00),
    (2025, 11, 52000.00),
    (2025, 12, 78000.00),
    (2026, 1, 41000.00),
    (2026, 2, 49000.00),
    (2026, 3, 63000.00);

-- 1. Advanced Window Functions & MoM Growth
SELECT 
    sale_year,
    sale_month,
    revenue,
    LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month) AS prev_month_revenue,
    revenue - LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month) AS mom_dollar_growth,
    (
        (revenue - LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month)) /
        NULLIF(LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month), 0.00) * 100.00
    )::NUMERIC(5, 2) AS mom_growth_pct,
    SUM(revenue) OVER (
        PARTITION BY sale_year 
        ORDER BY sale_month 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS ytd_cumulative_revenue
FROM monthly_revenue
ORDER BY sale_year, sale_month;

-- 2. Materialized View & Concurrent Refresh
DROP MATERIALIZED VIEW IF EXISTS mv_annual_revenue_summary;
CREATE MATERIALIZED VIEW mv_annual_revenue_summary AS
SELECT 
    sale_year,
    COUNT(*) AS total_months_recorded,
    SUM(revenue) AS total_annual_revenue,
    AVG(revenue)::NUMERIC(12, 2) AS avg_monthly_revenue
FROM monthly_revenue
GROUP BY sale_year;

CREATE UNIQUE INDEX idx_mv_annual_revenue_year ON mv_annual_revenue_summary (sale_year);

-- Non-blocking concurrent refresh
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_annual_revenue_summary;

SELECT * FROM mv_annual_revenue_summary;

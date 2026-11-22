-- ==============================================================================
-- DATABASE ENGINEERING MASTERY: MODULE 04 - ADVANCED SQL (MYSQL 8.4 LTS / 8.0)
-- ==============================================================================

USE fundamentals_db;

DROP TABLE IF EXISTS monthly_revenue;
CREATE TABLE monthly_revenue (
    sale_year INT NOT NULL,
    sale_month INT NOT NULL,
    revenue DECIMAL(12, 2) NOT NULL,
    PRIMARY KEY (sale_year, sale_month)
) ENGINE=InnoDB;

INSERT INTO monthly_revenue (sale_year, sale_month, revenue)
VALUES 
    (2025, 10, 45000.00),
    (2025, 11, 52000.00),
    (2025, 12, 78000.00),
    (2026, 1, 41000.00),
    (2026, 2, 49000.00),
    (2026, 3, 63000.00);

-- 1. Window Functions & MoM Growth in MySQL 8.0+
SELECT 
    sale_year,
    sale_month,
    revenue,
    LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month) AS prev_month_revenue,
    revenue - LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month) AS mom_dollar_growth,
    CAST(
        (revenue - LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month)) /
        NULLIF(LAG(revenue, 1) OVER (ORDER BY sale_year, sale_month), 0.00) * 100.00
    AS DECIMAL(5, 2)) AS mom_growth_pct,
    SUM(revenue) OVER (
        PARTITION BY sale_year 
        ORDER BY sale_month 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS ytd_cumulative_revenue
FROM monthly_revenue
ORDER BY sale_year, sale_month;

-- 2. Stored Procedure in MySQL
DELIMITER $$
DROP PROCEDURE IF EXISTS RecordMonthlyRevenue $$
CREATE PROCEDURE RecordMonthlyRevenue(
    IN p_year INT,
    IN p_month INT,
    IN p_rev DECIMAL(12, 2)
)
BEGIN
    INSERT INTO monthly_revenue (sale_year, sale_month, revenue)
    VALUES (p_year, p_month, p_rev)
    ON DUPLICATE KEY UPDATE revenue = p_rev;
END $$
DELIMITER ;

CALL RecordMonthlyRevenue(2026, 4, 71000.00);

SELECT * FROM monthly_revenue ORDER BY sale_year, sale_month;

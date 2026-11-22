# Module 04: Advanced SQL Exercises, Labs & Interview Masterclass

Welcome to the comprehensive assessment and interview masterclass for **Module 04: Advanced SQL**.

---

## 🎯 SECTION 1: Hands-on Analytical Query Labs

### Lab 4.1: Customer Retention & Month-over-Month Revenue Growth
Given a `monthly_revenue` dataset containing `(sale_year, sale_month, revenue)`:
- Write a single query using window functions that computes:
  1. Current month's revenue.
  2. Previous month's revenue using `LAG()`.
  3. Month-over-Month (MoM) dollar growth.
  4. MoM percentage growth: `(current - previous) / NULLIF(previous, 0) * 100`.
  5. Year-to-date (YTD) running revenue using window frames.

---

## 💡 SECTION 2: Complete Solutions to Labs

```sql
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
```

---

## 💼 SECTION 3: 20 Senior & Architect Interview Questions

### Q01: How do Window Functions differ internally from GROUP BY?
**Answer:** `GROUP BY` collapses multiple input rows sharing identical grouping keys into a single output summary row, discarding individual row identities. A Window Function performs calculations across a defined set of rows (the window partition) while **preserving the original identity and cardinality of every individual row** in the output stream.

### Q02: What is the difference between `RANK()` and `DENSE_RANK()`?
**Answer:** Both assign numerical ranks to rows based on `ORDER BY`. When duplicate values are encountered, both assign the same rank number to tied rows. However, `RANK()` introduces gaps in the sequence reflecting the count of tied rows (e.g., 1, 2, 2, **4**), whereas `DENSE_RANK()` always produces contiguous sequential integers without gaps (e.g., 1, 2, 2, **3**).

### Q03: What requirement must be met before executing `REFRESH MATERIALIZED VIEW CONCURRENTLY` in PostgreSQL?
**Answer:** The Materialized View **must have at least one `UNIQUE` index** that covers all rows without partial filters. PostgreSQL uses this unique index to identify rows during an in-memory diff comparison, updating the physical view concurrently in place while concurrent read queries continue accessing the existing data without lock contention.

### Q04: What is the difference between a Stored Procedure and a User-Defined Function (UDF)?
**Answer:** A User-Defined Function is called inside a query (`SELECT my_func(col) FROM table`), must return a value, and executes strictly within the calling transaction's snapshot without the ability to manage transaction boundaries. A Stored Procedure is invoked via `CALL my_procedure()`, does not need to return a value, and **can manage its own transactions**, executing `COMMIT` and `ROLLBACK` commands mid-execution.

### Q05: Why can excessive database triggers degrade transactional throughput in high-concurrency systems?
**Answer:** Triggers execute synchronously inside the database engine on the same connection and thread as the triggering statement. Every trigger evaluation adds CPU overhead, evaluates row comparisons, and prolongs the transaction duration. Because row and table locks are held until transaction commit, longer transaction execution dramatically increases lock contention, queue wait times, and deadlock probability.

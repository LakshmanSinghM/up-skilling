# Module 03: SQL Fundamentals Exercises, Labs & Interview Masterclass

Welcome to the comprehensive assessment and interview masterclass for **Module 03: SQL Fundamentals**.

---

## 🎯 SECTION 1: Hands-on Query & Debugging Labs

### Lab 3.1: Revenue Analytics & Safe Ratio Calculation
Given an `e_commerce_orders` table with columns: `order_id`, `customer_id`, `subtotal`, `discount_amount`, `tax_amount`, `status`:
- Write a single query that calculates:
  1. Total gross revenue (`subtotal + tax_amount`).
  2. Effective discount percentage: `discount_amount / (subtotal + discount_amount) * 100`, guarded against division by zero using `NULLIF`.
  3. Total count of paid orders vs. cancelled orders using filtered aggregates or conditional sums.
  4. Only include customers with at least 3 completed orders.

---

## 💡 SECTION 2: Complete Solutions to Labs

```sql
-- PostgreSQL 16 Solution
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
HAVING COUNT(*) FILTER (WHERE status = 'PAID') >= 3
ORDER BY gross_revenue DESC;
```

---

## 💼 SECTION 3: 20 Senior & Architect Interview Questions

### Q01: What is the logical execution order of an SQL query and why does it differ from lexical order?
**Answer:** The lexical order (syntax) begins with `SELECT ... FROM ... WHERE ...` to align with natural language. However, the logical processing order begins with `FROM & JOIN` (identifying source rows), followed by `WHERE` (filtering individual tuples), `GROUP BY` (bucketing), `HAVING` (filtering buckets), `SELECT` (evaluating expressions and assigning aliases), `DISTINCT` (deduplicating), `ORDER BY` (sorting), and `LIMIT/OFFSET` (windowing). This is why column aliases defined in `SELECT` cannot be referenced in `WHERE` clauses.

### Q02: Why does `WHERE col NOT IN (SELECT other_col FROM ...)` return empty if the subquery contains a NULL?
**Answer:** SQL evaluates `x NOT IN (A, B, NULL)` as `x <> A AND x <> B AND x <> NULL`. Since any comparison with `NULL` yields `UNKNOWN`, the expression simplifies to `TRUE AND TRUE AND UNKNOWN` $\rightarrow$ `UNKNOWN`. In SQL, a row is returned only when the `WHERE` predicate evaluates strictly to `TRUE`. Because `UNKNOWN` is not `TRUE`, all rows are discarded.

### Q03: What is the difference between `COUNT(*)`, `COUNT(1)`, and `COUNT(column)`?
**Answer:** `COUNT(*)` and `COUNT(1)` count all rows matching the query predicate, including rows where all columns are null. Both have identical execution plans in modern PostgreSQL and MySQL optimizers. `COUNT(column)` inspects the specified column's Null Bitmap and increments the counter only when `column IS NOT NULL`, completely ignoring null values.

### Q04: How does `HAVING` differ from `WHERE` in terms of memory and performance?
**Answer:** `WHERE` filters individual rows **before** they enter the grouping/aggregation engine, minimizing the memory needed to build in-memory hash aggregation tables. `HAVING` filters aggregate bucket summaries **after** all candidate rows have been aggregated in memory. Applying filters in `WHERE` rather than `HAVING` is significantly faster because it reduces the data volume entering the aggregation stage.

### Q05: What is `NULLIF` and why is it preferred over `CASE` when calculating rates?
**Answer:** `NULLIF(a, b)` returns `NULL` if $a = b$, otherwise returning $a$. In financial and analytical division (`revenue / clicks`), wrapping the divisor in `NULLIF(clicks, 0)` returns `NULL` if clicks is 0, safely producing a `NULL` result rather than crashing the transaction with an arithmetic division-by-zero exception. It is cleaner and more concise than verbose `CASE WHEN clicks = 0 THEN NULL ELSE revenue / clicks END`.

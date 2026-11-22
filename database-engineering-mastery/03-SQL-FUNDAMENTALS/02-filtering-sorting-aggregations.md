# 02. Filtering, Sorting, Grouping, and Aggregations

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Formulate complex boolean predicates in `WHERE` and analyze short-circuit evaluation in database query planners.
- Control sorting of missing values using standard `NULLS FIRST` and `NULLS LAST`.
- Differentiate between row-level filtering (`WHERE`) and group-level bucket filtering (`HAVING`).
- Utilize advanced aggregate features such as PostgreSQL's `FILTER (WHERE ...)` clause.
- Avoid common aggregation pitfalls involving `NULL` values.

---

## 2. Advanced Filtering: Pattern Matching & Short-Circuiting

### 2.1 String Matching: `LIKE`, `ILIKE`, and `REGEXP`
- **`LIKE`:** Case-sensitive pattern matching using `%` (any zero or more characters) and `_` (any single character).
- **`ILIKE` (PostgreSQL only):** Case-insensitive pattern matching.
- **Regular Expressions:**
  - PostgreSQL: `column ~ '^SKU-[0-9]{4}$'` (case-sensitive) or `~*` (case-insensitive).
  - MySQL: `column REGEXP '^[A-Z0-9]+$'`.

---

## 3. Sorting Mechanics: `ORDER BY` and `NULLS FIRST / LAST`

By default:
- **PostgreSQL:** Sorts `NULLS LAST` in `ASC` order, and `NULLS FIRST` in `DESC` order.
- **MySQL:** Always considers `NULL` smaller than any non-null value (places `NULL` at the top in `ASC`, and at the bottom in `DESC`).
- **Standard SQL Fix:** Explicitly specify the placement of nulls:
  ```sql
  SELECT product_name, discount_rate 
  FROM products 
  ORDER BY discount_rate DESC NULLS LAST;
  ```
  *(In MySQL, which lacks native `NULLS LAST` syntax, use: `ORDER BY discount_rate IS NULL, discount_rate DESC`)*.

---

## 4. `WHERE` vs. `HAVING` & Filtered Aggregates

```mermaid
flowchart LR
    RawRows["100,000 Raw Rows"] --> WhereFilter["WHERE status = 'COMPLETED'\n(Filters before grouping)"]
    WhereFilter --> Groups["GROUP BY customer_id\n(Aggregates rows into 5,000 customer buckets)"]
    Groups --> HavingFilter["HAVING SUM(amount) > 10,000\n(Filters grouped buckets)"]
    HavingFilter --> FinalRows["250 VIP Customers Output"]
```

### The PostgreSQL `FILTER (WHERE ...)` Clause (Senior Power Tool)
In standard SQL, computing conditional counts often requires awkward `CASE` expressions:
```sql
-- Standard SQL / MySQL:
SELECT 
    COUNT(CASE WHEN status = 'PAID' THEN 1 END) AS paid_count,
    COUNT(CASE WHEN status = 'REFUNDED' THEN 1 END) AS refund_count
FROM invoices;

-- Modern PostgreSQL (Clean & Fast):
SELECT 
    COUNT(*) FILTER (WHERE status = 'PAID') AS paid_count,
    COUNT(*) FILTER (WHERE status = 'REFUNDED') AS refund_count
FROM invoices;
```

---

## 5. PostgreSQL 16 & MySQL 8.4 Executable Implementation

```sql
-- PostgreSQL
SELECT 
    category,
    COUNT(*) AS total_items,
    COUNT(stock) FILTER (WHERE stock > 0) AS in_stock_count,
    AVG(unit_price)::NUMERIC(10, 2) AS avg_price,
    MAX(unit_price) AS max_price
FROM inventory_items
WHERE unit_price > 10.00
GROUP BY category
HAVING COUNT(*) >= 2
ORDER BY avg_price DESC;
```

```sql
-- MySQL
SELECT 
    category,
    COUNT(*) AS total_items,
    COUNT(CASE WHEN stock > 0 THEN 1 END) AS in_stock_count,
    CAST(AVG(unit_price) AS DECIMAL(10, 2)) AS avg_price,
    MAX(unit_price) AS max_price
FROM inventory_items
WHERE unit_price > 10.00
GROUP BY category
HAVING COUNT(*) >= 2
ORDER BY avg_price DESC;
```

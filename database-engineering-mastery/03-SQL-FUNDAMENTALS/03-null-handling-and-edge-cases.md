# 03. NULL Functions, Edge Cases, and Three-Valued Logic Defense

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Prevent runtime division-by-zero crashes using `NULLIF`.
- Provide robust fallback values using `COALESCE`.
- Perform null-safe equality checks using standard SQL `IS DISTINCT FROM` and MySQL `<=>`.
- Diagnose and neutralize the catastrophic `NOT IN (NULL)` subquery anomaly.
- Predict how `GROUP BY`, `UNION`, and `ORDER BY` treat multiple `NULL` values.

---

## 2. Core NULL Utility Functions

### 2.1 `COALESCE(val1, val2, ... valN)`
Returns the **first non-null expression** in its parameter list. Evaluated using short-circuit logic:
```sql
-- If nickname is NULL, fall back to first_name; if that's NULL, fall back to 'Guest'
SELECT COALESCE(nickname, first_name, 'Guest') AS display_name FROM users;
```

### 2.2 `NULLIF(val1, val2)`: The Division-by-Zero Lifesaver
Returns `NULL` if `val1 = val2`; otherwise returns `val1`.
- **The Problem:** In SQL, `SELECT 100 / 0;` crashes the query with:
  `ERROR: division by zero`.
- **The Solution:** Wrap the denominator in `NULLIF(denominator, 0)`:
  ```sql
  -- If total_clicks is 0, NULLIF turns 0 into NULL.
  -- Anything divided by NULL safely evaluates to NULL without crashing!
  SELECT 
      total_conversions::NUMERIC / NULLIF(total_clicks, 0) AS conversion_rate
  FROM ad_campaigns;
  ```

---

## 3. Null-Safe Equality: `IS DISTINCT FROM` vs. `<=>`

Standard `=` returns `UNKNOWN` when comparing nulls. What if you need to know if two columns changed in an audit trigger?
```sql
-- Standard equality fails:
-- (NULL = NULL) -> UNKNOWN -> evaluates to False!
-- (NULL <> NULL) -> UNKNOWN -> evaluates to False!

-- PostgreSQL (Standard SQL):
SELECT (NULL IS NOT DISTINCT FROM NULL); -- Returns TRUE!
SELECT (100 IS DISTINCT FROM NULL);       -- Returns TRUE!

-- MySQL:
SELECT (NULL <=> NULL); -- Null-Safe Equal Operator: Returns 1 (TRUE)!
SELECT (100 <=> NULL);  -- Returns 0 (FALSE)!
```

---

## 4. The `NOT IN (NULL)` Anti-Pattern

```sql
-- If blacklisted_merchants has even a SINGLE row with merchant_id IS NULL:
SELECT * FROM transactions 
WHERE merchant_id NOT IN (SELECT merchant_id FROM blacklisted_merchants);
-- RETURNS ZERO ROWS! EVERY TIME!
```

### Why?
`x NOT IN (1, 2, NULL)` expands logically to:
`x <> 1 AND x <> 2 AND x <> NULL` $\rightarrow$ `TRUE AND TRUE AND UNKNOWN` $\rightarrow$ **`UNKNOWN`**.
Because the predicate evaluates to `UNKNOWN`, the `WHERE` clause rejects every row!

### The Two Bulletproof Fixes:
```sql
-- Fix 1: Filter out NULL in subquery
SELECT * FROM transactions 
WHERE merchant_id NOT IN (
    SELECT merchant_id FROM blacklisted_merchants WHERE merchant_id IS NOT NULL
);

-- Fix 2 (Recommended & Faster): Use NOT EXISTS
SELECT * FROM transactions t
WHERE NOT EXISTS (
    SELECT 1 FROM blacklisted_merchants b WHERE b.merchant_id = t.merchant_id
);
```

---

## 5. Key Takeaways & Best Practices
- [x] Always guard division operations with `NULLIF(divisor, 0)`.
- [x] Prefer `NOT EXISTS` over `NOT IN` to prevent silent null filtering bugs.
- [x] Use `COALESCE` to provide default display values.
- [x] Use `IS DISTINCT FROM` (Postgres) or `<=>` (MySQL) for null-safe value comparisons in audit triggers.

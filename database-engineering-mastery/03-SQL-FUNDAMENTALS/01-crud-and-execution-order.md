# 01. CRUD Operations, Query Lifecycle & Logical Query Execution Order

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Dissect the 8-phase **Logical Query Execution Order** and explain why aliases defined in `SELECT` cannot be referenced in `WHERE`.
- Trace the internal server execution pipeline of `INSERT`, `UPDATE`, `DELETE`, and `SELECT` statements.
- Compare PostgreSQL and MySQL dialect differences in CRUD operations (`RETURNING` vs. `LAST_INSERT_ID()`).
- Analyze the performance and memory implications of pagination via `LIMIT` and `OFFSET`.

---

## 2. Logical Query Processing Order: How the Engine Reads Your Query

When you write an SQL query, the syntax begins with `SELECT`. However, **the database engine executes clauses in a completely different logical order**:

```mermaid
flowchart TD
    Step1["1. FROM & JOIN\n(Identify tables, evaluate Cartesian products, apply ON filters)"] --> Step2["2. WHERE\n(Filter individual rows based on boolean predicates)"]
    Step2 --> Step3["3. GROUP BY\n(Group remaining rows into buckets based on group keys)"]
    Step3 --> Step4["4. HAVING\n(Filter grouped buckets using aggregate expressions)"]
    Step4 --> Step5["5. SELECT\n(Evaluate expressions, compute projections, assign column aliases)"]
    Step5 --> Step6["6. DISTINCT\n(Eliminate duplicate rows from the projection set)"]
    Step6 --> Step7["7. ORDER BY\n(Sort the final rows ascending/descending)"]
    Step7 --> Step8["8. LIMIT & OFFSET\n(Skip offset rows and take the specified row count)"]

    style Step1 fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style Step2 fill:#ffebee,stroke:#c62828,stroke-width:2px
    style Step3 fill:#fff3e0,stroke:#f57c00,stroke-width:2px
    style Step4 fill:#fbe9e7,stroke:#d84315,stroke-width:2px
    style Step5 fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style Step6 fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
    style Step7 fill:#ede7f6,stroke:#4527a0,stroke-width:2px
    style Step8 fill:#eceff1,stroke:#455a64,stroke-width:2px
```

### Why Does This Matter in Practice?
- **Why can't you use a `SELECT` alias in `WHERE`?**
  ```sql
  -- ❌ INVALID! Fails with: column "total_revenue" does not exist!
  SELECT unit_price * quantity AS total_revenue
  FROM order_items
  WHERE total_revenue > 1000;
  ```
  Because `WHERE` (Phase 2) executes **before** `SELECT` (Phase 5), the alias `total_revenue` does not exist when the filter is evaluated!
- **Why CAN you use a `SELECT` alias in `ORDER BY`?**
  Because `ORDER BY` (Phase 7) executes **after** `SELECT` (Phase 5).

---

## 3. PostgreSQL vs. MySQL CRUD Dialect Differences

### The `RETURNING` Clause (PostgreSQL Advantage)
In PostgreSQL, any `INSERT`, `UPDATE`, or `DELETE` can append `RETURNING` to receive computed values in the same network round-trip:
```sql
-- PostgreSQL: Returns generated ID, timestamp, and computed values immediately
INSERT INTO users (email, username)
VALUES ('alice@example.com', 'alice')
RETURNING user_id, created_at;
```
In MySQL, you must execute a secondary call: `SELECT LAST_INSERT_ID();` or query the row again.

---

## 4. PostgreSQL 16 Implementation

```sql
CREATE TABLE inventory_items (
    item_id BIGSERIAL PRIMARY KEY,
    item_name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    unit_price NUMERIC(10, 2) NOT NULL,
    stock INT NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Batch INSERT with RETURNING
INSERT INTO inventory_items (item_name, category, unit_price, stock)
VALUES 
    ('Mechanical Keyboard', 'Electronics', 129.99, 40),
    ('Gaming Mouse', 'Electronics', 69.99, 85),
    ('Standing Desk', 'Furniture', 499.00, 15),
    ('Ergonomic Chair', 'Furniture', 349.50, 22),
    ('USB-C Hub', 'Electronics', 39.99, 120)
RETURNING item_id, item_name, unit_price;

-- Logical Execution Order demonstration:
SELECT 
    category,
    COUNT(item_id) AS total_items,
    AVG(unit_price)::NUMERIC(10, 2) AS avg_price,
    SUM(unit_price * stock) AS category_stock_value
FROM inventory_items
WHERE stock > 10
GROUP BY category
HAVING SUM(unit_price * stock) > 5000.00
ORDER BY category_stock_value DESC
LIMIT 10;
```

---

## 5. MySQL 8.4 LTS Implementation

```sql
USE fundamentals_db;

CREATE TABLE inventory_items (
    item_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    item_name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    unit_price DECIMAL(10, 2) NOT NULL,
    stock INT NOT NULL DEFAULT 0,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

INSERT INTO inventory_items (item_name, category, unit_price, stock)
VALUES 
    ('Mechanical Keyboard', 'Electronics', 129.99, 40),
    ('Gaming Mouse', 'Electronics', 69.99, 85),
    ('Standing Desk', 'Furniture', 499.00, 15),
    ('Ergonomic Chair', 'Furniture', 349.50, 22),
    ('USB-C Hub', 'Electronics', 39.99, 120);

SELECT 
    category,
    COUNT(item_id) AS total_items,
    CAST(AVG(unit_price) AS DECIMAL(10, 2)) AS avg_price,
    SUM(unit_price * stock) AS category_stock_value
FROM inventory_items
WHERE stock > 10
GROUP BY category
HAVING category_stock_value > 5000.00  -- Note: MySQL allows aliases in HAVING!
ORDER BY category_stock_value DESC
LIMIT 10;
```

---

## 6. Key Takeaways & Best Practices
- [x] Memorize the 8-phase logical query processing order.
- [x] In PostgreSQL, leverage `INSERT ... RETURNING *` to eliminate secondary `SELECT` round-trips.
- [x] Avoid deep offset pagination (`LIMIT 20 OFFSET 50000`); use keyset pagination instead.

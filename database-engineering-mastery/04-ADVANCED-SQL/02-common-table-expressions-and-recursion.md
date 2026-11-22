# 02. Common Table Expressions (CTEs) & Recursive Graph Traversal

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Decompose complex nested subqueries into readable, maintainable Common Table Expressions (CTEs).
- Control CTE optimization using PostgreSQL's `AS MATERIALIZED` vs. `AS NOT MATERIALIZED` directives.
- Traverse graph networks, organizational charts, and hierarchical Bill of Materials using `WITH RECURSIVE`.
- Implement depth limits and cycle detection to prevent infinite recursion in database engines.

---

## 2. Standard CTEs vs. Subqueries

```mermaid
flowchart LR
    subgraph NestedSubquery["Nested Subquery (Brittle & Hard to Read)"]
        S1["SELECT ... FROM (\n  SELECT ... FROM (\n    SELECT ... FROM orders\n  ) AS sub1\n) AS sub2"]
    end

    subgraph FactoredCTE["Common Table Expression (Clean Modular Pipeline)"]
        C1["WITH valid_orders AS (\n  SELECT ... FROM orders\n),\ncustomer_totals AS (\n  SELECT ... FROM valid_orders GROUP BY ...\n)\nSELECT * FROM customer_totals WHERE ..."]
    end

    style NestedSubquery fill:#ffebee,stroke:#c62828,stroke-width:2px
    style FactoredCTE fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
```

### 2.1 The Materialization Fence in PostgreSQL
- Prior to PostgreSQL 12, CTEs acted as **optimization fences**: the engine always materialized the CTE into a temporary memory table, preventing the query planner from pushing down `WHERE` clauses into the CTE.
- In PostgreSQL 12+: CTEs are inlined by default unless you explicitly specify:
  ```sql
  -- Forces inlining (default when referenced once):
  WITH cte AS NOT MATERIALIZED (...)
  -- Forces physical materialization (prevents re-computing expensive subqueries):
  WITH cte AS MATERIALIZED (...)
  ```

---

## 3. Bill of Materials (BOM) Recursive Traversal Example

In manufacturing, an assembled product consists of sub-assemblies, which consist of components:

```sql
CREATE TABLE bill_of_materials (
    parent_part_id BIGINT,
    child_part_id BIGINT NOT NULL,
    quantity_required INT NOT NULL CHECK (quantity_required > 0),
    PRIMARY KEY (parent_part_id, child_part_id)
);

-- Recursive query to explode all parts needed for final Assembly #100
WITH RECURSIVE exploded_bom AS (
    -- Anchor: Direct children of Part 100
    SELECT 
        child_part_id,
        quantity_required,
        1 AS assembly_depth
    FROM bill_of_materials
    WHERE parent_part_id = 100
    
    UNION ALL
    
    -- Recursive: Explode sub-components multiplying quantities
    SELECT 
        b.child_part_id,
        e.quantity_required * b.quantity_required,
        e.assembly_depth + 1
    FROM bill_of_materials b
    INNER JOIN exploded_bom e ON b.parent_part_id = e.child_part_id
)
SELECT 
    child_part_id,
    SUM(quantity_required) AS total_units_needed
FROM exploded_bom
GROUP BY child_part_id;
```

---

## 4. Key Takeaways & Best Practices
- [x] Use CTEs to make complex data transformations self-documenting.
- [x] Use `WITH RECURSIVE` for tree/graph structures (BOM, categories, follower graphs).
- [x] Always implement depth checks (`assembly_depth <= 10`) or cycle detection to prevent runaway recursion.

# 01. Window Functions, Ranking, and Moving Aggregates

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain how window functions compute values across related rows without collapsing rows like `GROUP BY`.
- Differentiate between `ROW_NUMBER()`, `RANK()`, and `DENSE_RANK()`.
- Compute moving averages and running balances using window frame specifications (`ROWS BETWEEN ...`).
- Query time-series differences and trends using `LEAD()` and `LAG()`.
- Compare PostgreSQL and MySQL execution plans for window operations.

---

## 2. Window Functions vs. GROUP BY: The Fundamental Distinction

```mermaid
flowchart TD
    subgraph GroupByModel["GROUP BY: Collapses Rows"]
        R1["Row 1 (Dept: Eng, $100k)"]
        R2["Row 2 (Dept: Eng, $120k)"]
        R1 & R2 --> GB["GROUP BY Dept"]
        GB --> Out1["1 Summary Row (Dept: Eng, Avg: $110k)"]
    end

    subgraph WindowModel["Window Function OVER(): Preserves Every Row"]
        W1["Row 1 (Alice, Eng, $100k)"]
        W2["Row 2 (Bob, Eng, $120k)"]
        W1 & W2 --> WF["OVER (PARTITION BY Dept)"]
        WF --> OutW1["Row 1 (Alice, Eng, $100k, DeptAvg: $110k)"]
        WF --> OutW2["Row 2 (Bob, Eng, $120k, DeptAvg: $110k)"]
    end

    style GroupByModel fill:#ffebee,stroke:#c62828,stroke-width:2px
    style WindowModel fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
```

---

## 3. Ranking Functions: `ROW_NUMBER()` vs. `RANK()` vs. `DENSE_RANK()`

What happens when two employees have the identical salary (\$100,000)?

| Employee | Salary | `ROW_NUMBER()` | `RANK()` (Gaps) | `DENSE_RANK()` (No Gaps) |
| :--- | :---: | :---: | :---: | :---: |
| Alice | \$120,000 | 1 | 1 | 1 |
| Bob | \$100,000 | 2 | 2 | 2 |
| Charlie | \$100,000 | 3 | 2 | 2 |
| David | \$90,000 | 4 | **4 (Skips 3!)** | **3 (Contiguous)** |

---

## 4. Window Frame Specification: Moving Averages & Running Totals

```sql
SUM(amount) OVER (
    PARTITION BY account_id 
    ORDER BY transaction_date 
    ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
) AS 3_day_moving_sum
```
- **`ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`:** Default frame when `ORDER BY` is present. Computes cumulative running total from the start of the partition.
- **`ROWS BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING`:** Looks ahead to future rows.

---

## 5. PostgreSQL 16 & MySQL 8.4 Implementation

```sql
-- PostgreSQL & MySQL Compatible Window Query
SELECT 
    employee_id,
    dept_id,
    full_name,
    salary,
    -- Ranking within department
    DENSE_RANK() OVER (PARTITION BY dept_id ORDER BY salary DESC) AS dept_salary_rank,
    -- Running total of department payroll
    SUM(salary) OVER (
        PARTITION BY dept_id 
        ORDER BY salary DESC 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS running_dept_payroll,
    -- Previous salary in department to calculate difference
    LAG(salary, 1) OVER (PARTITION BY dept_id ORDER BY salary DESC) AS previous_higher_salary,
    -- Gap to higher salary
    LAG(salary, 1) OVER (PARTITION BY dept_id ORDER BY salary DESC) - salary AS salary_gap
FROM staff_members;
```

---

## 6. Key Takeaways & Best Practices
- [x] Use `DENSE_RANK()` when you need contiguous rank positions without gaps.
- [x] Explicitly define `ROWS BETWEEN` frames when computing running aggregates; relying on default `RANGE BETWEEN` frames can cause unexpected performance degradation on duplicate timestamps.
- [x] Use `LEAD()` and `LAG()` to calculate delta metrics between consecutive events without expensive self-joins.

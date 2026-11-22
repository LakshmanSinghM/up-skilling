# 01. Database Anomalies & Functional Dependencies

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Identify and reproduce the three destructive relational anomalies: **Insertion Anomaly**, **Update Anomaly**, and **Deletion Anomaly**.
- Define mathematical **Functional Dependencies ($X \rightarrow Y$)**, Armstrong's Axioms, and determinant attributes.
- Differentiate between **Full Functional Dependencies**, **Partial Dependencies**, and **Transitive Dependencies**.
- Formulate why bad schema design leads to multi-gigabyte data redundancy and disk I/O bloat.

---

## 2. The Three Destructive Database Anomalies

Consider an unnormalized table `employee_project_allocation`:
`emp_id | emp_name | dept_name | project_id | project_name | hourly_rate`

```mermaid
flowchart TD
    subgraph Anomalies["The 3 Relational Anomalies"]
        A1["1. Insertion Anomaly\nCannot insert a new Department or Project without assigning an Employee!"]
        A2["2. Update Anomaly\nIf 'Finance' moves to a new building, we must update 50,000 employee rows. If one fails, the database is in an inconsistent state!"]
        A3["3. Deletion Anomaly\nIf the only employee working on 'Project Apollo' leaves the company and their row is deleted, the entire Project Apollo record vanishes!"]
    end

    style Anomalies fill:#ffebee,stroke:#c62828,stroke-width:2px
```

---

## 3. Functional Dependencies ($X \rightarrow Y$)

A **Functional Dependency** is a mathematical constraint between two sets of attributes:
> Given attributes $X$ and $Y$ in relation $R$, $X \rightarrow Y$ ($X$ functionally determines $Y$) if and only if each value of $X$ is associated with **exactly one** value of $Y$.

### Types of Dependencies:
1. **Full Functional Dependency:** $Y$ depends on the entire candidate key $X$, and not on any subset of $X$ (e.g., `{order_id, item_id} -> quantity`).
2. **Partial Dependency:** $Y$ depends on a **subset** of a composite candidate key (e.g., `{order_id, item_id} -> order_date`, where `order_date` depends solely on `order_id`!). **Violates 2NF.**
3. **Transitive Dependency:** $X \rightarrow Y$ and $Y \rightarrow Z$, where $X$ is the primary key and $Y$ is not a candidate key (e.g., `emp_id -> dept_id` and `dept_id -> dept_manager`). Therefore, `emp_id -> dept_manager` is transitive! **Violates 3NF.**

---

## 4. Key Takeaways
- Relational anomalies threaten data consistency and cause silent record loss.
- Normalization is the systematic decomposition of tables to ensure that every non-key attribute depends on **"the key, the whole key, and nothing but the key"**.

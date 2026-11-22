# 06. Cascading Operations & Referential Integrity Constraints

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Compare all SQL declarative cascade actions: `CASCADE`, `SET NULL`, `SET DEFAULT`, `RESTRICT`, and `NO ACTION`.
- Analyze the internal performance and lock contention caused by deep multi-table cascade deletions.
- Contrast database-level cascade triggers with JPA / Hibernate application-level cascades (`CascadeType.ALL`, `orphanRemoval = true`).
- Formulate safe architectural rules for cascading deletions in financial, medical, and e-commerce systems.

---

## 2. Cascade Actions Taxonomy

| Cascade Action | What happens on `DELETE` of Parent? | What happens on `UPDATE` of Parent PK? | Best Used For |
| :--- | :--- | :--- | :--- |
| **`CASCADE`** | Deletes all child rows automatically. | Updates child FK values automatically. | Tightly coupled composition (e.g., `Order -> OrderItems`). |
| **`SET NULL`** | Sets child FK columns to `NULL`. | Sets child FK columns to `NULL`. | Optional relationships (e.g., `Employee -> Manager`). |
| **`RESTRICT`** | Immediately aborts and rolls back if children exist. | Aborts if children exist. | Default safeguard (e.g., deleting a Customer who has Orders). |
| **`NO ACTION`** | Defers check until end of transaction (in Postgres with `DEFERRABLE`). | Defers check until commit. | Complex cyclical batch updates within a transaction. |

---

## 3. Database-Level Cascade vs. JPA Hibernate Cascade

```mermaid
flowchart TD
    subgraph DBCascade["Database-Level Cascade: ON DELETE CASCADE"]
        Client1["Spring Boot / psql"] -->|1 SQL Command: DELETE FROM orders WHERE id=10| Engine["PostgreSQL / MySQL Storage Engine"]
        Engine -->|Engine internally deletes 50 items in C/C++| Disk["Disk Tablespace"]
        Note1["Fast, atomic, zero network round-trips!"]
    end

    subgraph JPACascade["JPA / Hibernate Cascade: CascadeType.ALL + orphanRemoval"]
        Client2["Spring Boot: orderRepo.delete(order)"] --> Hib["Hibernate Session"]
        Hib -->|SELECT items WHERE order_id=10| DB2["Database"]
        Hib -->|Individual DELETE FROM order_items WHERE id=1| DB2
        Hib -->|Individual DELETE FROM order_items WHERE id=2| DB2
        Hib -->|Individual DELETE FROM orders WHERE id=10| DB2
        Note2["Generates 51 individual SQL statements over JDBC network!"]
    end

    style DBCascade fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
    style JPACascade fill:#ffebee,stroke:#c62828,stroke-width:2px
```

### The Production Law:
- In production high-scale systems, **always declare `ON DELETE CASCADE` at the database DDL level** for composition relationships.
- If you rely purely on Hibernate's `CascadeType.REMOVE`, Hibernate loads all child entities into JVM memory first and issues individual `DELETE` statements over JDBC, causing network saturation and lock contention!

---

## 4. Key Takeaways & Best Practices
- [x] Use `ON DELETE CASCADE` only for private child entities that cannot meaningfully exist without the parent (e.g., `OrderItems`, `AuditDetails`).
- [x] Never use `ON DELETE CASCADE` on root business aggregates (e.g., deleting a `Customer` must NEVER cascade-delete their financial `Invoices`; use `ON DELETE RESTRICT`).
- [x] Use `ON DELETE SET NULL` for optional references (e.g., assigned support agent, manager).
- [x] Always create an explicit B+Tree index on foreign key columns to prevent cascade deletes from performing full table sequential scans.

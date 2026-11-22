# Module 02: Relational Design Exercises, Labs & Interview Masterclass

Welcome to the comprehensive assessment and interview masterclass for **Module 02: Relational Database Design**.

---

## 🎯 SECTION 1: Hands-on Schema Design & Debugging Labs

### Lab 2.1: Multi-Tenant Healthcare Medical Record Schema
**Objective:** Design a schema for Patients, Doctors, Appointments, and Medical Prescriptions.
- A Patient has exactly one MedicalProfile (`@MapsId` pattern).
- An Appointment links one Patient and one Doctor.
- A Prescription belongs to an Appointment and contains multiple Medication Items.
- If a Doctor is deleted, historical appointments must remain intact (`ON DELETE SET NULL` or `RESTRICT`).

---

### Lab 2.2: The Missing Reverse Index Bug
**Scenario:** In an e-commerce platform with 10 million products and 5,000 categories, the product category mapping table is defined as:
```sql
CREATE TABLE product_categories (
    product_id BIGINT NOT NULL,
    category_id BIGINT NOT NULL,
    PRIMARY KEY (product_id, category_id)
);
```
Querying products for a given category (`WHERE category_id = 42`) takes 4.5 seconds and causes 100% CPU utilization.
**Task:** Identify why the query fails to use the primary key index and write the exact DDL fix.

---

## 💡 SECTION 2: Complete Solutions to Labs

### Solution 2.2: The Missing Reverse Index Fix
**Root Cause:** The composite primary key index is sorted in B+Tree order by `(product_id, category_id)`. Because `category_id` is the second column, it violates the **Leftmost Prefix Rule** for queries filtering only by `category_id`. The database engine cannot seek and must scan all 10 million rows.
**The Fix:**
```sql
CREATE INDEX idx_product_categories_reverse ON product_categories (category_id, product_id);
```

---

## 💼 SECTION 3: 20 Senior & Architect Interview Questions

### Q01: What is the architectural difference between a Unique Constraint and a Unique Index?
**Answer:** Functionally, both enforce that no two rows share the same non-null value. Internally, a Unique Constraint is a logical metadata declaration in the database catalog, but the storage engine **implements and enforces** that constraint by automatically creating a physical **Unique B+Tree Index**. In both PostgreSQL and MySQL, creating a unique constraint creates a backing unique index.

### Q02: Why does Hibernate `@OneToOne` with `fetch = FetchType.LAZY` often trigger eager loading anyway?
**Answer:** In a bidirectional `@OneToOne`, the parent table does not have a foreign key column pointing to the child. When Hibernate loads the parent entity, it cannot know whether the child property should be `null` or an uninitialized lazy bytecode proxy without querying the child table. Because a Java proxy cannot be null, Hibernate is forced to execute an immediate secondary SQL query (`SELECT * FROM child WHERE parent_id = ?`) to check for existence, defeating lazy loading.

### Q03: When should you use a Shared Primary Key (`@MapsId`) over a Unique Foreign Key in a 1:1 relationship?
**Answer:** Use a Shared Primary Key when the child entity's lifecycle is strictly dependent on and coterminous with the parent (e.g., `User` and `UserProfile`, `Order` and `OrderInvoice`). It saves disk storage by eliminating an extra index, guarantees maximum leaf page locality in clustered tables (MySQL InnoDB), and enforces true physical 1:1 cardinality.

### Q04: Why must Foreign Key columns be indexed manually in PostgreSQL?
**Answer:** PostgreSQL does NOT automatically create indexes on foreign key columns. If an FK is unindexed:
1. Joining parent and child tables requires a sequential scan or hash join rather than an index scan.
2. Executing an `UPDATE` or `DELETE` on the parent table forces PostgreSQL to acquire a share lock and execute a **Full Table Scan** on the child table to verify referential integrity, causing severe lock contention.

### Q05: What is the Leftmost Prefix Rule and how does it apply to composite primary keys in junction tables?
**Answer:** A composite B+Tree index on columns `(A, B)` sorts data first by `A`, and then by `B` within equal values of `A`. A query filtering `WHERE A = ?` or `WHERE A = ? AND B = ?` can perform an index seek. However, a query filtering only `WHERE B = ?` cannot use the index for seeking because values of `B` are scattered across different values of `A`. Therefore, a junction table requires a reverse index on `(B)` or `(B, A)`.

### Q06: What is the difference between `ON DELETE RESTRICT` and `ON DELETE NO ACTION`?
**Answer:** In standard SQL, `RESTRICT` immediately aborts the statement if referenced child rows exist. `NO ACTION` performs the check at the end of the statement or at the end of the transaction if marked `DEFERRABLE INITIALLY DEFERRED` (in PostgreSQL). This allows temporary intermediate constraint violations during complex batch updates within a single transaction.

### Q07: Why is JPA `@ManyToMany` considered an anti-pattern in enterprise Spring Boot projects?
**Answer:** Naive JPA `@ManyToMany` hides the junction table. You cannot add audit columns (`created_at`, `status`, `assigned_by`) to the relationship without refactoring the code. Furthermore, Hibernate manages `@ManyToMany` collections inefficiently: modifying a collection can cause Hibernate to delete all existing junction rows for that entity and re-insert them. An explicit associative entity with `@EmbeddedId` and `@MapsId` is the production standard.

### Q08: How do you prevent infinite loops in recursive SQL queries when modeling self-referencing hierarchies?
**Answer:** By maintaining a cycle-tracking path array:
`ARRAY[employee_id] AS path` in the anchor member, and concatenating `h.path || e.employee_id` in the recursive member, with the guard: `WHERE NOT (e.employee_id = ANY(h.path))`. In MySQL 8.0, use the native `CYCLE employee_id RESTRICT` syntax.

### Q09: What is `orphanRemoval = true` in JPA and how does it differ from `CascadeType.REMOVE`?
**Answer:** `CascadeType.REMOVE` propagates the delete operation from parent to child only when `entityManager.remove(parent)` is called. `orphanRemoval = true` additionally deletes child rows if they are simply disconnected from the parent collection in memory (e.g., `parent.getChildren().remove(child)`), issuing a `DELETE FROM child WHERE id = ?`.

### Q10: How does MySQL InnoDB physically cluster a table, and how does this affect primary key design?
**Answer:** InnoDB stores table data directly inside the leaf nodes of the Primary Key B+Tree. Because rows are physically ordered on disk by the primary key, using a sequential key (`BIGINT AUTO_INCREMENT` or `UUIDv7`) appends rows sequentially to the end of the table. Using a random key (`UUIDv4`) forces random inserts across arbitrary pages, causing constant page splits and fragmented disk I/O.

# 03. SQL Command Categories, Data Types, NULL Semantics, and Constraints

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Classify any SQL statement into its correct taxonomic category: DDL, DML, DQL, DCL, or TCL.
- Map fundamental SQL data types to Java 17 primitives, classes, and Hibernate column definitions.
- Master SQL's **Three-Valued Logic (3VL)** and avoid silent bugs caused by `NULL` comparisons.
- Implement declarative integrity constraints (`PRIMARY KEY`, `NOT NULL`, `UNIQUE`, `CHECK`, `DEFAULT`).
- Trace the internal storage footprint of numeric, character, and temporal data types in PostgreSQL and MySQL.

---

## 2. Prerequisites
- Completion of [`01-data-database-dbms.md`](./01-data-database-dbms.md) and [`02-relational-model-tables-schemas-instances.md`](./02-relational-model-tables-schemas-instances.md).
- Understanding of basic boolean logic (AND, OR, NOT).

---

## 3. Beginner Explanation
Imagine filling out a government passport application form:
- **The Structure (DDL):** The designer decides there will be a field called "Date of Birth" and that it must be a valid date.
- **Filling it out (DML):** You write your name and birthdate into the boxes.
- **Reading it (DQL):** An immigration officer looks up your record by passport number.
- **Permissions (DCL):** Only accredited officers are allowed to stamp or inspect the document.
- **Submitting it (TCL):** You hand over the form and pay the fee. If you change your mind before signing, you cancel and tear up the draft (**Rollback**); once signed and stamped, it is permanent (**Commit**).
- **What is NULL?**
  If a question asks: *"What is your spouse's name?"* and you are unmarried, the field is not a blank string `""` or zero `0`. It is **Unknown / Not Applicable**. That is **NULL**.
  In database logic, asking *"Does NULL equal NULL?"* returns **UNKNOWN**, not True!

---

## 4. Technical Explanation

### 4.1 SQL Command Taxonomy
SQL (ANSI/ISO Standard) statements fall into five operational categories:

```mermaid
flowchart TD
    SQL["Structured Query Language (SQL)"]
    
    DDL["1. DDL: Data Definition Language\n(Modifies Database Catalog & Structure)\nCREATE, ALTER, DROP, TRUNCATE"]
    DML["2. DML: Data Manipulation Language\n(Mutates Row Data)\nINSERT, UPDATE, DELETE"]
    DQL["3. DQL: Data Query Language\n(Reads Data Without Mutation)\nSELECT"]
    DCL["4. DCL: Data Control Language\n(Manages Security & Permissions)\nGRANT, REVOKE"]
    TCL["5. TCL: Transaction Control Language\n(Manages ACID Transaction Boundaries)\nCOMMIT, ROLLBACK, SAVEPOINT"]

    SQL --> DDL
    SQL --> DML
    SQL --> DQL
    SQL --> DCL
    SQL --> TCL

    style DDL fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style DML fill:#fff3e0,stroke:#f57c00,stroke-width:2px
    style DQL fill:#e8f5e9,stroke:#388e3c,stroke-width:2px
    style DCL fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
    style TCL fill:#ffebee,stroke:#d32f2f,stroke-width:2px
```

### 4.2 The Crucial Difference: `TRUNCATE` vs. `DELETE`
A classic senior interview question with profound internal storage consequences:
- **`DELETE FROM table;` (DML):**
  - Scans and deletes rows one by one.
  - Generates a WAL/Redo log entry for **every single deleted row**.
  - Does NOT reclaim disk space immediately (in PostgreSQL, marks tuples as dead, requiring `VACUUM`).
  - Fires `BEFORE DELETE` and `AFTER DELETE` database triggers.
  - Can be rolled back inside a transaction.
- **`TRUNCATE TABLE table;` (DDL):**
  - Deallocates the table's underlying physical data pages at the OS file level.
  - Creates a new empty storage file/fork.
  - Generates minimal logging (logs the file deallocation, not individual rows).
  - Resets identity/auto-increment sequences (in Postgres with `RESTART IDENTITY`).
  - Does NOT fire row-level triggers. Orders of magnitude faster for large tables!

---

## 5. Internal Working: Three-Valued Logic (3VL) & NULL Representation

### 5.1 How NULL is Stored on Disk (The Null Bitmap)
Does storing `NULL` in a column consume disk space?
- In both PostgreSQL and MySQL, every row header contains a **Null Bitmap** (a bit array where 1 bit represents each nullable column).
- If column 3 is `NULL`, its bit is set to `1`.
- In the data payload section of the row, **zero bytes are allocated** for that column!
- *Takeaway:* `NULL` values in variable-width columns do not consume storage space in the tuple payload beyond their single bit in the header bitmap.

### 5.2 Three-Valued Logic Truth Tables

```mermaid
flowchart LR
    subgraph 3VLLogic["Three-Valued Logic (3VL) Truth Matrix"]
        A["Condition: status = NULL"] --> B["Evaluates to UNKNOWN (NOT True, NOT False!)"]
        B --> C["WHERE clause only returns rows where predicate is TRUE"]
        C --> D["Row is DISCARDED silently!"]
    end
```

| Expression | Evaluates To | Rule to Remember |
| :--- | :---: | :--- |
| `NULL = NULL` | **`UNKNOWN`** | Never use `=` with NULL. Use `IS NULL`. |
| `NULL <> NULL` | **`UNKNOWN`** | Never use `<>` with NULL. Use `IS NOT NULL`. |
| `TRUE AND UNKNOWN` | **`UNKNOWN`** | If unknown could be False, outcome is unknown. |
| `FALSE AND UNKNOWN`| **`FALSE`** | False dominates in AND logic. |
| `TRUE OR UNKNOWN` | **`TRUE`** | True dominates in OR logic. |
| `NOT UNKNOWN` | **`UNKNOWN`** | Inverting unknown remains unknown. |

---

## 6. Fundamental Data Types: PostgreSQL vs. MySQL vs. Java 17

| Logical Category | PostgreSQL 16+ | MySQL 8.4 LTS | Java 17+ / Hibernate | Storage / Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Small Integer** | `SMALLINT` | `SMALLINT` | `short` / `java.lang.Short` | 2 Bytes ($-32,768$ to $32,767$) |
| **Standard Integer** | `INTEGER` / `INT` | `INT` | `int` / `java.lang.Integer` | 4 Bytes ($-2.14 \times 10^9$ to $2.14 \times 10^9$) |
| **Large Integer** | `BIGINT` | `BIGINT` | `long` / `java.lang.Long` | 8 Bytes ($-9.22 \times 10^{18}$ to $9.22 \times 10^{18}$) |
| **Exact Monetary / Decimal**| `NUMERIC(p,s)` / `DECIMAL`| `DECIMAL(p,s)` | `java.math.BigDecimal` | Arbitrary precision. Never use Float/Double for money! |
| **Floating Point** | `DOUBLE PRECISION` | `DOUBLE` | `double` / `java.lang.Double` | 8 Bytes IEEE 754. Fast scientific math only. |
| **Variable String** | `VARCHAR(n)` / `TEXT` | `VARCHAR(n)` | `java.lang.String` | In Postgres, `TEXT` and `VARCHAR` have identical performance. |
| **Fixed String** | `CHAR(n)` | `CHAR(n)` | `java.lang.String` | Padded with trailing spaces. Avoid unless fixed format (e.g. ISO code). |
| **Boolean** | `BOOLEAN` | `TINYINT(1)` / `BOOLEAN` | `boolean` / `java.lang.Boolean`| MySQL treats `BOOLEAN` as an alias for `TINYINT(1)` (0 or 1). |
| **Timestamp with Timezone** | `TIMESTAMPTZ` | `TIMESTAMP` | `java.time.Instant` / `OffsetDateTime` | Converts to UTC internally on disk. Mandatory for production. |
| **UUID** | `UUID` (Native 16-byte) | `BINARY(16)` or `VARCHAR(36)` | `java.util.UUID` | Postgres stores native 16 bytes. MySQL requires conversion functions. |
| **Structured Document**| `JSONB` | `JSON` | `java.lang.String` / `JsonNode` | Postgres `JSONB` is decomposed binary (indexed via GIN). |

---

## 7. Real-World Examples
- **The NOT IN (NULL) Trap in Production:**
  A developer writes an anti-fraud check:
  ```sql
  SELECT * FROM transactions 
  WHERE merchant_id NOT IN (SELECT blocked_merchant_id FROM blacklisted_merchants);
  ```
  If `blacklisted_merchants` contains a single row where `blocked_merchant_id` is `NULL`, the subquery evaluates:
  `merchant_id <> 101 AND merchant_id <> NULL` $\rightarrow$ `TRUE AND UNKNOWN` $\rightarrow$ **`UNKNOWN`**.
  The entire query returns **ZERO records**, allowing fraudulent transactions through!
  *Fix:* Always filter `WHERE blocked_merchant_id IS NOT NULL` or use `NOT EXISTS`.

---

## 8. PostgreSQL Implementation (v16+)

```sql
-- 1. Create table demonstrating constraints and data types
CREATE TABLE products (
    product_id BIGSERIAL PRIMARY KEY,
    sku VARCHAR(30) NOT NULL UNIQUE,
    product_name VARCHAR(200) NOT NULL,
    description TEXT,
    unit_price NUMERIC(10, 2) NOT NULL DEFAULT 0.00,
    cost_price NUMERIC(10, 2) NOT NULL,
    stock_quantity INT NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    metadata JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- Table-level declarative constraints
    CONSTRAINT chk_unit_price_positive CHECK (unit_price >= 0.00),
    CONSTRAINT chk_stock_non_negative CHECK (stock_quantity >= 0),
    CONSTRAINT chk_margin_valid CHECK (unit_price >= cost_price)
);

-- 2. Insert valid records
INSERT INTO products (sku, product_name, unit_price, cost_price, stock_quantity, metadata)
VALUES 
    ('SKU-LAPTOP-01', 'Enterprise Ultrabook 14', 1299.99, 900.00, 45, '{"brand": "Dell", "ram_gb": 32}'),
    ('SKU-MOUSE-01', 'Wireless Ergonomic Mouse', 49.99, 20.00, 150, '{"brand": "Logitech", "wireless": true}');

-- 3. Test constraint violation (Fails with chk_margin_valid)
-- INSERT INTO products (sku, product_name, unit_price, cost_price) VALUES ('SKU-ERR', 'Loss Item', 50.00, 100.00);
-- ERROR: new row for relation "products" violates check constraint "chk_margin_valid"

-- 4. Three-Valued Logic demonstration
SELECT 
    product_id, sku, description,
    (description = NULL) AS direct_equality_check,  -- Evaluates to NULL!
    (description IS NULL) AS correct_null_check      -- Evaluates to TRUE!
FROM products
WHERE description IS NULL;
```

---

## 9. MySQL Implementation (v8.4 LTS / v8.0)

```sql
-- 1. Create table demonstrating constraints and data types in MySQL
CREATE TABLE products (
    product_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    sku VARCHAR(30) NOT NULL UNIQUE,
    product_name VARCHAR(200) NOT NULL,
    description TEXT,
    unit_price DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    cost_price DECIMAL(10, 2) NOT NULL,
    stock_quantity INT NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    metadata JSON,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    -- MySQL 8.0.16+ fully enforces CHECK constraints!
    CONSTRAINT chk_unit_price_positive CHECK (unit_price >= 0.00),
    CONSTRAINT chk_stock_non_negative CHECK (stock_quantity >= 0),
    CONSTRAINT chk_margin_valid CHECK (unit_price >= cost_price)
) ENGINE=InnoDB;

-- 2. Insert valid records
INSERT INTO products (sku, product_name, unit_price, cost_price, stock_quantity, metadata)
VALUES 
    ('SKU-LAPTOP-01', 'Enterprise Ultrabook 14', 1299.99, 900.00, 45, '{"brand": "Dell", "ram_gb": 32}'),
    ('SKU-MOUSE-01', 'Wireless Ergonomic Mouse', 49.99, 20.00, 150, '{"brand": "Logitech", "wireless": true}');

-- 3. Three-Valued Logic demonstration
SELECT 
    product_id, sku, description,
    (description = NULL) AS direct_equality_check,
    (description IS NULL) AS correct_null_check
FROM products
WHERE description IS NULL;
```

---

## 10. Java / Spring Boot Entity Implementation

```java
package com.upskill.database.catalog.entity;

import jakarta.persistence.*;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import org.hibernate.annotations.CreationTimestamp;

import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(
    name = "products",
    uniqueConstraints = {
        @UniqueConstraint(name = "uq_product_sku", columnNames = "sku")
    }
)
public class ProductEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "product_id")
    private Long productId;

    @NotBlank(message = "SKU is mandatory")
    @Column(name = "sku", nullable = false, length = 30)
    private String sku;

    @NotBlank(message = "Product name cannot be blank")
    @Column(name = "product_name", nullable = false, length = 200)
    private String productName;

    @Column(name = "description", columnDefinition = "TEXT")
    private String description;

    @NotNull
    @DecimalMin(value = "0.00")
    @Column(name = "unit_price", nullable = false, precision = 10, scale = 2)
    private BigDecimal unitPrice = BigDecimal.ZERO;

    @NotNull
    @DecimalMin(value = "0.00")
    @Column(name = "cost_price", nullable = false, precision = 10, scale = 2)
    private BigDecimal costPrice;

    @Min(0)
    @Column(name = "stock_quantity", nullable = false)
    private Integer stockQuantity = 0;

    @Column(name = "is_active", nullable = false)
    private Boolean isActive = Boolean.TRUE;

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    public ProductEntity() {}

    // Getters and Setters omitted for standard bean compliance
    public Long getProductId() { return productId; }
    public String getSku() { return sku; }
    public void setSku(String sku) { this.sku = sku; }
    public BigDecimal getUnitPrice() { return unitPrice; }
    public void setUnitPrice(BigDecimal unitPrice) { this.unitPrice = unitPrice; }
}
```

---

## 11. Expected Outputs

```text
 product_id |      sku      | description | direct_equality_check | correct_null_check 
------------+---------------+-------------+-----------------------+--------------------
          1 | SKU-LAPTOP-01 | NULL        | NULL                  | t
          2 | SKU-MOUSE-01  | NULL        | NULL                  | t
(2 rows)
```
*(Notice `direct_equality_check` outputs `NULL` / `UNKNOWN`, whereas `correct_null_check` correctly returns boolean `true`).*

---

## 12. Performance Considerations
- **`VARCHAR(255)` Myth in PostgreSQL:** In MySQL, older versions treated `VARCHAR` lengths below 255 differently for length byte storage. In PostgreSQL, `VARCHAR(n)` and `TEXT` use the identical internal `varlena` storage structure with zero performance difference. However, specifying lengths is still recommended for domain boundary validation.
- **`CHECK` Constraints vs. Application Validation:** Database `CHECK` constraints execute at the C engine level in microseconds. They prevent data corruption from rogue migration scripts, direct DBA edits, or multiple microservices that bypass Spring validation.

---

## 13. Production Use Cases
- **Financial Account Balances:** Every financial database enforces `CHECK (balance >= 0.00)` on the database layer. Even if a race condition in application Java code attempts to overdraft an account, the database rejects the `UPDATE` at the disk engine level.

---

## 14. Common Mistakes & Anti-Patterns
1. **Using `FLOAT` or `DOUBLE` for Money:** Causes irreversible rounding bugs (e.g. \$0.10 + \$0.20 = \$0.30000000000000004). Always use `NUMERIC` / `DECIMAL`.
2. **Writing `WHERE column = NULL`:** This condition will never match any row, even if the column contains `NULL`. Always write `WHERE column IS NULL`.
3. **Assuming `COUNT(column)` Counts Nulls:** `COUNT(*)` counts all rows in the partition; `COUNT(column_name)` silently skips rows where `column_name IS NULL`.

---

## 15. Failure Scenarios & Post-Mortems
- **The "Unbounded String" Memory Outage:** A table column was defined as `TEXT` without length bounds. An external API payload delivered a 400MB base64 PDF into the column. When a batch query loaded 1,000 entities into Hibernate, the JVM crashed with `java.lang.OutOfMemoryError: Java heap space`.

---

## 16. Best Practices & Production Checklist
- [x] Always declare columns as `NOT NULL` by default unless business logic explicitly permits absence of value.
- [x] Use `TIMESTAMPTZ` (Postgres) or `TIMESTAMP` (MySQL) to prevent timezone drift.
- [x] Use `NUMERIC(p,s)` / `DECIMAL(p,s)` for all monetary and financial quantities.
- [x] Protect state transitions with `CHECK` constraints at the database level.

---

## 17. Comprehensive Interview Questions & Deep Answers

### Q1: What is Three-Valued Logic (3VL) in SQL and how does it affect boolean evaluation in WHERE clauses?
**Answer:** Standard Boolean algebra is two-valued (`TRUE`, `FALSE`). Because SQL accommodates missing or unknown data (`NULL`), it implements Three-Valued Logic with truth values: `TRUE`, `FALSE`, and `UNKNOWN`. 
Any comparison operator (`=`, `<>`, `<`, `>`) involving a `NULL` yields `UNKNOWN`. In a `WHERE` clause, rows are only returned if the overall predicate evaluates to `TRUE`. If a predicate evaluates to `UNKNOWN` or `FALSE`, the row is filtered out.

### Q2: Why is `TRUNCATE` categorized as DDL while `DELETE` is DML, and what are the performance ramifications?
**Answer:** `DELETE` operates on row-level tuple contents, firing triggers, generating individual WAL/Redo logging for every tuple, and preserving table storage structure, classifying it as DML. `TRUNCATE` operates on the catalog and storage metadata level, allocating a brand-new storage file fork and releasing the previous page blocks, classifying it as DDL. Because `TRUNCATE` avoids row-by-row scanning and logging, it completes in constant time $\mathcal{O}(1)$ regardless of whether the table contains 10 rows or 100 million rows.

---

## 18. Practical Exercises
1. **Exercise 3.1:** Write a table definition for a `user_accounts` table enforcing: unique email, non-negative balance, default active status, and creation timestamp.
2. **Exercise 3.2:** Write a query that computes both `COUNT(*)` and `COUNT(discount_code)` on an orders table where some discount codes are null. Observe the difference.
3. **Exercise 3.3:** Construct an SQL demonstration proving that `NULL = NULL` does not return true in a `CASE` statement.

---

## 19. Solutions to Exercises

### Solution 3.3:
```sql
SELECT 
    CASE 
        WHEN NULL = NULL THEN 'EQUAL'
        WHEN NULL IS NULL THEN 'IS NULL MATCHED'
        ELSE 'UNKNOWN / NOT EQUAL'
    END AS result;
-- Output: 'IS NULL MATCHED' (proves NULL = NULL fails to evaluate to TRUE).
```

---

## 20. Key Takeaways
- SQL is divided into DDL (structure), DML (rows), DQL (queries), DCL (security), and TCL (transactions).
- `NULL` is not zero or blank; it represents unknown information and follows Three-Valued Logic.
- Declarative constraints (`CHECK`, `NOT NULL`, `UNIQUE`) provide bulletproof data integrity that survives application bugs.
- Always use `NUMERIC` for monetary values and timezone-aware timestamps for temporal audit logs.

---

## 21. Official References
- [PostgreSQL 16 Documentation: Data Types](https://www.postgresql.org/docs/16/datatype.html)
- [PostgreSQL 16 Documentation: Constraints](https://www.postgresql.org/docs/16/ddl-constraints.html)
- [MySQL 8.4 Reference Manual: Data Types](https://dev.mysql.com/doc/refman/8.4/en/data-types.html)

---

## 22. Related Topics
- Previous: [`02-relational-model-tables-schemas-instances.md`](./02-relational-model-tables-schemas-instances.md)
- Next: [`04-database-engines-client-server-connections.md`](./04-database-engines-client-server-connections.md)
- Advanced Constraints & Relationships: [`../02-RELATIONAL-DATABASE-DESIGN/`](../02-RELATIONAL-DATABASE-DESIGN/)

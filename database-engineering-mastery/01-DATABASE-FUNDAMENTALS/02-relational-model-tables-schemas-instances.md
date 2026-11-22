# 02. The Relational Model, Tables, Schemas, Instances, and Architecture

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Formulate the mathematical foundation of E.F. Codd's Relational Model (Relations, Tuples, Attributes, Domains).
- Differentiate between a physical database instance and logical database schemas across PostgreSQL and MySQL.
- Analyze the internal anatomy of a database table: physical pages, tuple storage, slot pointers, and row headers.
- Contrast PostgreSQL's multi-database/multi-schema hierarchy with MySQL's database-as-schema convention.
- Design clean, standard-compliant relational structures in both PostgreSQL and MySQL.

---

## 2. Prerequisites
- Completion of [`01-data-database-dbms.md`](./01-data-database-dbms.md).
- Basic understanding of set theory (sets, subsets, cartesian products).
- Familiarity with Java classes, fields, and records.

---

## 3. Beginner Explanation
Think of a database like an **international airport**:
- **The Airport Infrastructure (The Instance):** The runways, control tower, air traffic controllers, and fuel pumps running in real-time. This is the **Instance** (the running database server process in memory).
- **The Airlines Operating in the Airport (Databases / Schemas):** Inside the airport, Delta, Emirates, and Lufthansa each have their own check-in desks, lounges, and gates. This is a **Database / Schema** (a logical partition keeping different applications separate).
- **The Flight Schedule Board (A Table):** A grid with named columns (Flight Number, Destination, Departure Time, Status).
- **Each Row on the Board (A Row / Record):** One specific flight (`AA101`, `New York`, `10:30 AM`, `On Time`).
- **Each Category on the Board (A Column / Attribute):** `Departure Time` (which only accepts valid clock times, not customer names).

---

## 4. Technical Explanation

### 4.1 The Relational Mathematical Foundation
Introduced by Edgar F. Codd (IBM) in 1970, the relational model replaces tree-based hierarchical databases with mathematical **First-Order Predicate Logic** and **Set Theory**:
- **Relation $\approx$ Table:** An unordered mathematical set of tuples sharing a common heading. Because it is a set, a pure relation **cannot contain duplicate tuples**.
- **Tuple $\approx$ Row:** An ordered set of attribute values representing a concrete instance of an entity.
- **Attribute $\approx$ Column:** A named element of a tuple heading associated with a defined domain.
- **Domain $\approx$ Data Type:** The set of all permissible atomic values for an attribute (e.g., integers, valid emails).

### 4.2 Database Instance vs. Database Schemas
A critical area of confusion for Java backend developers is how PostgreSQL and MySQL define "databases" and "schemas":

```mermaid
flowchart TD
    subgraph PostgresHierarchy["PostgreSQL Hierarchy"]
        PostgresInstance["PostgreSQL Cluster / Instance\n(Port 5432, shared_buffers)"]
        PostgresDB1["Database: production_db"]
        PostgresDB2["Database: analytics_db"]
        PostgresSchema1["Schema: public"]
        PostgresSchema2["Schema: sales"]
        PostgresSchema3["Schema: billing"]
        Table1["Table: orders"]
        
        PostgresInstance --> PostgresDB1
        PostgresInstance --> PostgresDB2
        PostgresDB1 --> PostgresSchema1
        PostgresDB1 --> PostgresSchema2
        PostgresDB1 --> PostgresSchema3
        PostgresSchema2 --> Table1
    end

    subgraph MySQLHierarchy["MySQL Hierarchy"]
        MySQLInstance["MySQL Instance\n(Port 3306, innodb_buffer_pool)"]
        MySQLSchema1["Database / Schema: sales_db\n(CREATE DATABASE = CREATE SCHEMA)"]
        MySQLSchema2["Database / Schema: billing_db"]
        Table2["Table: orders"]
        
        MySQLInstance --> MySQLSchema1
        MySQLInstance --> MySQLSchema2
        MySQLSchema1 --> Table2
    end

    style PostgresHierarchy fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style MySQLHierarchy fill:#fff3e0,stroke:#f57c00,stroke-width:2px
```

- **In PostgreSQL:**
  - An **Instance (Cluster)** manages multiple independent physical **Databases**.
  - Inside a single Database, you have multiple **Schemas** (namespaces, e.g., `sales.orders`, `billing.orders`).
  - Cross-database queries are not permitted in standard queries without foreign data wrappers (`postgres_fdw`). Cross-schema queries within the same database are trivial (`sales.orders JOIN billing.invoices`).
- **In MySQL:**
  - A **Database** and a **Schema** are completely synonymous! In MySQL syntax, `CREATE SCHEMA sales` and `CREATE DATABASE sales` execute the identical internal command.
  - Cross-database queries on the same MySQL instance are natively supported: `SELECT * FROM sales_db.orders JOIN billing_db.invoices`.

---

## 5. Internal Working: Physical Page Layout of a Table

How does a database engine physically lay out rows on disk inside an 8KB page (PostgreSQL) or 16KB page (MySQL)?

```mermaid
flowchart TD
    subgraph PageLayout["Anatomy of an 8KB Database Page (PostgreSQL Block)"]
        Header["Page Header (24 bytes)\n- LSN (Log Sequence Number)\n- Free space pointers (pd_lower, pd_upper)"]
        ItemIdArray["Line Pointer / ItemId Array (grows downwards)\n[Ptr 1: Offset 8100, Len 96]\n[Ptr 2: Offset 8000, Len 100]\n[Ptr 3: Offset 7880, Len 120]"]
        FreeSpace["Unallocated Free Space\n(Available for new tuples)"]
        TupleData["Tuple / Row Data Heap Storage (grows upwards from bottom)\n[Tuple 3: User Charlie]\n[Tuple 2: User Bob]\n[Tuple 1: User Alice]"]
        
        Header --> ItemIdArray
        ItemIdArray --> FreeSpace
        FreeSpace --> TupleData
    end

    style PageLayout fill:#f3e5f5,stroke:#7b1fa2,stroke-width:2px
```

### The Slotted-Page Architecture:
1. **The Page Header:** Stores metadata, checksums, and the transaction log boundary (LSN).
2. **Line Pointers (ItemIds):** Array at the top of the page growing downward. Each item ID contains a byte offset pointing to where the row data actually begins inside the page.
3. **Free Space Window:** Empty space between the line pointer array and the bottom tuple storage.
4. **Tuple Storage:** Physical row bytes growing upward from the bottom of the page.
5. **Why this design?**
   - **Stable Row Identifiers:** In PostgreSQL, an index points to `(page_number, line_pointer_index)` called a `ctid`. If a row is updated in place, only the internal byte offset changes; the `ctid` stays stable, avoiding expensive secondary index rewrites!

---

## 6. Mermaid Diagrams

### 6.1 Logical vs Physical Storage Mapping
```mermaid
graph TD
    LogicalView["Logical View: Application Level"]
    LogicalTable["Table: customers (100,000 Rows)"]
    
    PhysicalView["Physical View: Disk File System"]
    File1["PostgreSQL Data File: base/16384/24576 (Chunk 1: 1 GB)"]
    File2["PostgreSQL Data File: base/16384/24576.1 (Chunk 2: 1 GB)"]
    Pages["Divided into 8KB Blocks / Pages"]

    LogicalView --> LogicalTable
    LogicalTable --> PhysicalView
    PhysicalView --> File1
    PhysicalView --> File2
    File1 --> Pages
```

---

## 7. Real-World Examples
- **Multi-Tenant SaaS with PostgreSQL Schemas:** A multi-tenant HR application serves 50 corporate clients. Instead of running 50 separate database servers, it runs one PostgreSQL database with 50 isolated schemas (`tenant_acme.employees`, `tenant_globex.employees`). Each tenant's data is strictly partitioned by schema namespace, sharing connection pools and buffer memory.
- **Microservices Schema Boundary (MySQL):** A large e-commerce backend runs `user_service`, `catalog_service`, and `order_service`. In development, all three schemas (`user_db`, `catalog_db`, `order_db`) reside on a single MySQL instance, enabling lightweight local testing without multiple container overhead.

---

## 8. PostgreSQL Implementation (v16+)

```sql
-- 1. Create multiple distinct schemas inside our database
CREATE SCHEMA IF NOT EXISTS sales;
CREATE SCHEMA IF NOT EXISTS billing;

-- 2. Set search_path (schema resolution order)
SET search_path TO sales, public;

-- 3. Create tables in separate schemas
CREATE TABLE sales.customers (
    customer_id BIGSERIAL PRIMARY KEY,
    company_name VARCHAR(150) NOT NULL,
    tax_identifier VARCHAR(50) NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE billing.invoices (
    invoice_id BIGSERIAL PRIMARY KEY,
    customer_id BIGINT NOT NULL REFERENCES sales.customers(customer_id),
    total_amount NUMERIC(12, 2) NOT NULL CHECK (total_amount >= 0.00),
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
    issued_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- 4. Cross-schema transactional query
INSERT INTO sales.customers (company_name, tax_identifier)
VALUES ('Apex Global Technologies', 'US-EIN-987654321');

INSERT INTO billing.invoices (customer_id, total_amount, status)
VALUES (1, 14500.00, 'ISSUED');

-- 5. Query joining across schemas
SELECT 
    c.customer_id,
    c.company_name,
    i.invoice_id,
    i.total_amount,
    i.status
FROM sales.customers c
INNER JOIN billing.invoices i ON c.customer_id = i.customer_id;

-- 6. Inspect physical page internals using pg_buffercache or ctid
SELECT ctid, customer_id, company_name FROM sales.customers;
```

---

## 9. MySQL Implementation (v8.4 LTS / v8.0)

```sql
-- 1. Create separate databases (schemas)
CREATE DATABASE IF NOT EXISTS sales_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE DATABASE IF NOT EXISTS billing_db CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

-- 2. Create tables in their respective databases
CREATE TABLE sales_db.customers (
    customer_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    company_name VARCHAR(150) NOT NULL,
    tax_identifier VARCHAR(50) NOT NULL UNIQUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE billing_db.invoices (
    invoice_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    total_amount DECIMAL(12, 2) NOT NULL,
    status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
    issued_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_inv_customer FOREIGN KEY (customer_id) 
        REFERENCES sales_db.customers(customer_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- 3. Insert records across schemas
INSERT INTO sales_db.customers (company_name, tax_identifier)
VALUES ('Apex Global Technologies', 'US-EIN-987654321');

INSERT INTO billing_db.invoices (customer_id, total_amount, status)
VALUES (1, 14500.00, 'ISSUED');

-- 4. Cross-database relational join
SELECT 
    c.customer_id,
    c.company_name,
    i.invoice_id,
    i.total_amount,
    i.status
FROM sales_db.customers c
INNER JOIN billing_db.invoices i ON c.customer_id = i.customer_id;
```

---

## 10. Java / Spring Boot Implementation

How to configure Spring Data JPA to bind to specific schemas in PostgreSQL or MySQL:

```java
package com.upskill.database.domain;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
// Schema mapping: Specifies that this entity belongs to the 'sales' schema
@Table(name = "customers", schema = "sales")
public class CustomerEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "customer_id")
    private Long customerId;

    @Column(name = "company_name", nullable = false, length = 150)
    private String companyName;

    @Column(name = "tax_identifier", nullable = false, unique = true, length = 50)
    private String taxIdentifier;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    public CustomerEntity() {}

    public CustomerEntity(String companyName, String taxIdentifier) {
        this.companyName = companyName;
        this.taxIdentifier = taxIdentifier;
    }

    public Long getCustomerId() { return customerId; }
    public String getCompanyName() { return companyName; }
    public String getTaxIdentifier() { return taxIdentifier; }
}
```

```java
package com.upskill.database.domain;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
// Points to the 'billing' schema while maintaining a foreign entity link
@Table(name = "invoices", schema = "billing")
public class InvoiceEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    @Column(name = "invoice_id")
    private Long invoiceId;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "customer_id", nullable = false)
    private CustomerEntity customer;

    @Column(name = "total_amount", nullable = false, precision = 12, scale = 2)
    private BigDecimal totalAmount;

    @Column(name = "status", nullable = false, length = 30)
    private String status = "DRAFT";

    @Column(name = "issued_at", nullable = false)
    private Instant issuedAt = Instant.now();

    public InvoiceEntity() {}

    public InvoiceEntity(CustomerEntity customer, BigDecimal totalAmount, String status) {
        this.customer = customer;
        this.totalAmount = totalAmount;
        this.status = status;
    }

    public Long getInvoiceId() { return invoiceId; }
    public CustomerEntity getCustomer() { return customer; }
    public BigDecimal getTotalAmount() { return totalAmount; }
    public String getStatus() { return status; }
}
```

---

## 11. Expected Outputs

```text
 customer_id |       company_name       | invoice_id | total_amount | status 
-------------+--------------------------+------------+--------------+--------
           1 | Apex Global Technologies |          1 |     14500.00 | ISSUED
(1 row)
```

In PostgreSQL, inspecting `ctid`:
```text
 ctid  | customer_id |       company_name       
-------+-------------+--------------------------
 (0,1) |           1 | Apex Global Technologies
(1 row)
```
*(Explanation: `(0,1)` indicates Page 0, Slot Pointer 1).*

---

## 12. Performance Considerations
- **Schema Switching Overhead:** In PostgreSQL, switching `search_path` dynamically per query incurs planner invalidation overhead. In Spring Boot multi-tenant applications, setting schema qualification directly on the entity (`schema = "tenant_xyz"`) or configuring tenant-specific data sources is significantly faster.
- **Physical Page Size Tradeoffs:**
  - PostgreSQL's **8KB page size** is optimal for transactional OLTP workloads with random single-row lookups.
  - MySQL InnoDB's **16KB page size** fits more rows per B+Tree leaf, reducing tree height, but reads more unused bytes into the buffer pool on random point reads.

---

## 13. Production Use Cases
- **Enterprise Core Banking:** Uses strict multi-schema segregation (`ledger`, `clearing`, `customers`, `audit`) within a single database cluster to enforce granular RBAC permissions. Database users belonging to the Customer service are revoked from reading raw `clearing` tables.

---

## 14. Common Mistakes & Anti-Patterns
1. **Confusing MySQL Databases with PostgreSQL Databases:** Attempting to run cross-database joins in PostgreSQL without realizing they are completely isolated physical clusters requiring `postgres_fdw`.
2. **Hardcoding Schemas in Queries:** Writing `SELECT * FROM public.orders` in application repositories. If you migrate the table to a dedicated schema or use multi-tenancy, the queries break.
3. **Ignoring Tuple Headers Overhead:** A row is not just the sum of its column bytes! PostgreSQL adds a **23-byte tuple header** (`xmin`, `xmax`, `ctid`, mask flags) to every single row. Storing 1 billion rows with a 4-byte integer costs 27GB of disk, not 4GB!

---

## 15. Failure Scenarios & Post-Mortems
- **The Out-of-Bounds `ctid` Crash:** A custom database migration script corrupted page headers, causing line pointers to point to byte offsets beyond the 8KB page boundary (`pd_upper` corruption). PostgreSQL immediately halted queries with `PANIC: corrupted item pointer`. The database had to be brought up in recovery mode using `zero_damaged_pages = on`.

---

## 16. Best Practices & Production Checklist
- [x] Use meaningful schema namespaces (`sales`, `inventory`, `identity`) rather than dumping all 200 tables into the default `public` schema.
- [x] Configure connection pools to set the default schema upon handshake (`currentSchema=sales` in PostgreSQL JDBC URL).
- [x] Ensure all table names follow lower-case snake_case conventions (`customer_orders`, not `CustomerOrders`).

---

## 17. Comprehensive Interview Questions & Deep Answers

### Q1: What does `ctid` represent in PostgreSQL and why is it not recommended to use it as a persistent identifier?
**Answer:** `ctid` (Current Tuple ID) is a system column representing the physical location of a row version on disk, expressed as a pair: `(page_number, item_offset)`. It is NOT persistent because PostgreSQL uses Multi-Version Concurrency Control (MVCC). When an `UPDATE` executes, PostgreSQL writes a brand new tuple to a new disk location and marks the old tuple dead. The `ctid` changes upon every update and `VACUUM FULL`. Persistent identity must always be provided by a primary key.

### Q2: How does MySQL InnoDB physically organize rows inside a table compared to PostgreSQL?
**Answer:** In MySQL InnoDB, tables are organized as an **Index-Organized Clustered Index** keyed by the Primary Key. The table data *is* the B+Tree leaf nodes. In PostgreSQL, tables are organized as **Unordered Heap Files**; rows are inserted wherever space is available, and all indexes (including the Primary Key) are secondary B+Trees containing pointers (`ctid`) back to the heap pages.

---

## 18. Practical Exercises
1. **Exercise 2.1:** Create three schemas in PostgreSQL: `hr`, `payroll`, and `security`. Create an `employees` table in `hr` and an `employee_salaries` table in `payroll` referencing `hr.employees`.
2. **Exercise 2.2:** In MySQL, create two databases `ecommerce_store` and `ecommerce_warehouse`. Create a table in each and execute a cross-database join query.
3. **Exercise 2.3:** Inspect the PostgreSQL `ctid` of a row before and after executing an `UPDATE` statement. Document whether the `ctid` changes.

---

## 19. Solutions to Exercises

### Solution 2.3:
```sql
-- Initial insert
INSERT INTO sales.customers (company_name, tax_identifier) VALUES ('Test Corp', 'TAX-111');
SELECT ctid, customer_id, company_name FROM sales.customers WHERE tax_identifier = 'TAX-111';
-- Output: (0, 2)

-- Update the row
UPDATE sales.customers SET company_name = 'Test Corp Updated' WHERE tax_identifier = 'TAX-111';
SELECT ctid, customer_id, company_name FROM sales.customers WHERE tax_identifier = 'TAX-111';
-- Output: (0, 3) -> Notice the ctid changed because a new tuple was created!
```

---

## 20. Key Takeaways
- The Relational Model is based on mathematical set theory: relations have no duplicate rows and no inherent ordering.
- A database instance is the running OS process and memory pool; schemas and databases are logical organization boundaries.
- PostgreSQL schemas are namespaces within a database; MySQL treats databases and schemas as synonymous.
- PostgreSQL tables are Heap files; MySQL tables are Clustered B+Tree indexes.

---

## 21. Official References
- [PostgreSQL 16 Documentation: Database Clusters and Schemas](https://www.postgresql.org/docs/16/ddl-schemas.html)
- [PostgreSQL Internals: Page Layout and Heap Tuples](https://www.postgresql.org/docs/16/storage-page-layout.html)
- [MySQL 8.4 Reference Manual: Tablespaces and InnoDB Physical Structure](https://dev.mysql.com/doc/refman/8.4/en/innodb-tablespace.html)

---

## 22. Related Topics
- Previous: [`01-data-database-dbms.md`](./01-data-database-dbms.md)
- Next: [`03-sql-categories-datatypes-constraints.md`](./03-sql-categories-datatypes-constraints.md)
- Clustered vs Secondary Indexes: [`../06-INDEXING-AND-QUERY-EXECUTION/`](../06-INDEXING-AND-QUERY-EXECUTION/)

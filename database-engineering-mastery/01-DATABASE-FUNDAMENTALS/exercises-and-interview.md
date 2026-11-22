# Module 01: Comprehensive Exercises, Assessment Labs & Interview Masterclass

Welcome to the assessment and interview preparation companion for **Module 01: Database Fundamentals**.

---

## 🎯 SECTION 1: Hands-on Coding & Schema Design Labs

### Lab 1.1: E-Commerce Inventory & Constraints Lab
**Objective:** Construct a bulletproof product catalog schema in both PostgreSQL and MySQL enforcing:
- SKU unique formatting (uppercase alphanumeric, 8 to 20 characters).
- Price strictly greater than zero.
- Reorder threshold non-negative.
- Status restricted to `DRAFT`, `PUBLISHED`, `ARCHIVED`.
- Automatic UTC creation and update timestamps.

---

### Lab 1.2: The Three-Valued Logic Defense Lab
**Scenario:** A company processes loan approvals. A junior developer writes:
```sql
SELECT applicant_id, credit_score, approval_status 
FROM loan_applications 
WHERE credit_score >= 650 AND is_bankrupt <> TRUE;
```
If `is_bankrupt` is `NULL` (e.g., bankruptcy check pending), explain why this query silently excludes eligible applicants, and rewrite the query to safely handle `NULL`.

---

### Lab 1.3: Connection Exhaustion Simulation Lab
**Objective:** Write a small Java application or JMeter script that connects directly to PostgreSQL without connection pooling. Observe the operating system process creation in Linux / Windows and measure the memory consumption.

---

## 💡 SECTION 2: Complete Solutions to Assessment Labs

### Solution 1.1: E-Commerce Catalog Schema

#### PostgreSQL 16 Implementation:
```sql
CREATE TYPE product_status AS ENUM ('DRAFT', 'PUBLISHED', 'ARCHIVED');

CREATE TABLE catalog_products (
    product_id BIGSERIAL PRIMARY KEY,
    sku VARCHAR(20) NOT NULL,
    title VARCHAR(255) NOT NULL,
    unit_price NUMERIC(10, 2) NOT NULL,
    reorder_threshold INT NOT NULL DEFAULT 10,
    status product_status NOT NULL DEFAULT 'DRAFT',
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    
    CONSTRAINT uq_product_sku UNIQUE (sku),
    CONSTRAINT chk_sku_format CHECK (sku ~ '^[A-Z0-9\-]{8,20}$'),
    CONSTRAINT chk_price_positive CHECK (unit_price > 0.00),
    CONSTRAINT chk_reorder_threshold_positive CHECK (reorder_threshold >= 0)
);

-- Trigger to auto-update updated_at timestamp in PostgreSQL
CREATE OR REPLACE FUNCTION update_timestamp_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_catalog_products_updated_at
BEFORE UPDATE ON catalog_products
FOR EACH ROW EXECUTE FUNCTION update_timestamp_column();
```

#### MySQL 8.4 LTS Implementation:
```sql
CREATE TABLE catalog_products (
    product_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    sku VARCHAR(20) NOT NULL,
    title VARCHAR(255) NOT NULL,
    unit_price DECIMAL(10, 2) NOT NULL,
    reorder_threshold INT NOT NULL DEFAULT 10,
    status ENUM('DRAFT', 'PUBLISHED', 'ARCHIVED') NOT NULL DEFAULT 'DRAFT',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    CONSTRAINT uq_product_sku UNIQUE (sku),
    CONSTRAINT chk_sku_format CHECK (sku REGEXP '^[A-Z0-9\-]{8,20}$'),
    CONSTRAINT chk_price_positive CHECK (unit_price > 0.00),
    CONSTRAINT chk_reorder_threshold_positive CHECK (reorder_threshold >= 0)
) ENGINE=InnoDB;
```

---

### Solution 1.2: Three-Valued Logic Fix
**Analysis:** In SQL, if `is_bankrupt` is `NULL`, the expression `is_bankrupt <> TRUE` evaluates to `UNKNOWN`. In a `WHERE` clause, `credit_score >= 650 AND UNKNOWN` evaluates to `UNKNOWN`, which evaluates to `FALSE` for row inclusion. The row is discarded!
**Corrected Query:**
```sql
SELECT applicant_id, credit_score, approval_status 
FROM loan_applications 
WHERE credit_score >= 650 
  AND (is_bankrupt IS NULL OR is_bankrupt = FALSE);
```
Or using ANSI `IS NOT TRUE`:
```sql
SELECT applicant_id, credit_score, approval_status 
FROM loan_applications 
WHERE credit_score >= 650 
  AND is_bankrupt IS NOT TRUE;
```

---

## 💼 SECTION 3: 20 Senior Interview Questions & Production Scenarios

### Q01: What is the primary difference between a relational database and a non-relational (NoSQL) document database?
**Answer:** An RDBMS organizes data into mathematically structured two-dimensional tables (relations) with strict schemas, enforcing ACID properties across multi-table joins and declarative constraints at the engine level. A document database (e.g., MongoDB) stores semi-structured, schema-less JSON/BSON trees, prioritizing flexible horizontal scaling and hierarchical denormalization over normalized ACID relations.

### Q02: What happens under the hood when a database executes a query involving `NULL` values?
**Answer:** The database evaluates predicates using Three-Valued Logic (3VL: True, False, Unknown). The engine inspects the row's Null Bitmap in the tuple header; if marked null, column data is skipped. Comparisons like `= NULL` yield `UNKNOWN` rather than `TRUE` or `FALSE`. `WHERE` clauses discard any row whose predicate does not evaluate strictly to `TRUE`.

### Q03: Why does `TRUNCATE` execute in milliseconds on a 500-million row table while `DELETE` takes minutes or hours?
**Answer:** `DELETE` is a row-level DML operation that scans every row, generates undo/redo logging for every tuple, fires triggers, and retains the physical pages. `TRUNCATE` is a DDL operation that alters the system catalog, unlinks/deallocates the underlying storage file blocks on disk, and creates a fresh empty file fork, avoiding per-row logging completely.

### Q04: How does PostgreSQL physically store a row on disk?
**Answer:** Rows are stored inside 8KB slotted pages within heap files. At the top of the page is a 24-byte header, followed by an array of line pointers (ItemId pointers) growing downward. Tuple data bytes grow upward from the bottom of the page. Each tuple contains a 23-byte header (`xmin`, `xmax`, `ctid`, null bitmap) followed by the actual column values.

### Q05: What is the difference between PostgreSQL's process model and MySQL's thread model?
**Answer:** PostgreSQL uses a process-per-connection model where the master process (`postmaster`) calls `fork()` to create an isolated operating system process for each client, requiring ~5–10MB of RAM per connection. MySQL uses a single process (`mysqld`) with a thread-per-connection model, allocating lighter threads from an internal thread cache.

### Q06: What is a "torn page" write and how do PostgreSQL and MySQL prevent it?
**Answer:** Operating system disk blocks are typically 512 bytes or 4KB, while database pages are 8KB (PostgreSQL) or 16KB (MySQL). If the server crashes or loses power midway through writing an 8KB page, the block becomes corrupted (half new, half old). PostgreSQL prevents this via **Full Page Writes (FPW)** in the WAL after a checkpoint. MySQL prevents it via the **Doublewrite Buffer**, writing complete pages to a contiguous disk buffer before updating table files.

### Q07: Why should financial systems never use `FLOAT` or `DOUBLE`?
**Answer:** IEEE 754 floating-point numbers represent numbers in binary scientific notation, which cannot represent certain base-10 fractions (e.g., 0.1) exactly. Arithmetic accumulates floating-point drift over time. Financial systems must use exact-precision `NUMERIC(p,s)` or `DECIMAL(p,s)` which store digits as base-10 integer pairs.

### Q08: What is the role of the database Write-Ahead Log (WAL / Redo Log)?
**Answer:** The WAL decouples in-memory transactional changes from slow random disk writes. Changes are appended sequentially to the WAL buffer and flushed to disk on `COMMIT` via `fsync()`. If the system crashes, recovery replays the WAL to reconstruct in-memory modifications that had not yet been flushed to data files.

### Q09: What is the difference between a database and a schema in MySQL vs PostgreSQL?
**Answer:** In MySQL, `DATABASE` and `SCHEMA` are identical synonyms (`CREATE DATABASE sales` $\equiv$ `CREATE SCHEMA sales`). In PostgreSQL, a database is an isolated physical cluster boundary, while a schema is a logical namespace inside a database (`database.schema.table`).

### Q10: Why does setting a database connection pool size to 200 on an 8-core CPU often degrade performance?
**Answer:** An 8-core CPU can execute at most 8 hardware threads simultaneously. Having 200 active connections forces the OS kernel to spend the majority of its time performing thread context switches and invalidating CPU caches. A small pool size (e.g., 16–20) keeps CPU cores saturated with query work.

### Q11: What is a Surrogate Key vs a Natural Key?
**Answer:** A Natural Key is an attribute with intrinsic real-world business meaning (e.g., Social Security Number, ISBN). A Surrogate Key is an artificial, system-generated identifier (e.g., auto-incrementing `BIGSERIAL` or `UUID`) with no business meaning, chosen to insulate foreign keys from real-world data changes.

### Q12: How does `COUNT(*)` differ from `COUNT(column_name)`?
**Answer:** `COUNT(*)` counts the total number of rows in the table or group, regardless of whether column values are null. `COUNT(column_name)` counts only rows where `column_name IS NOT NULL`, completely ignoring null values.

### Q13: Why is `CHAR(n)` generally discouraged in modern relational design?
**Answer:** `CHAR(n)` pads values with trailing spaces up to length $n$, wasting storage and memory bandwidth. In PostgreSQL, `VARCHAR(n)` and `TEXT` have zero padding overhead and identical high performance. `CHAR` is only justified for strict, fixed-length tokens like 2-letter ISO country codes.

### Q14: What is the purpose of `TIMESTAMPTZ` in PostgreSQL?
**Answer:** `TIMESTAMPTZ` takes incoming timestamps with timezone offsets, converts them to UTC, and stores them as an 8-byte microsecond integer since the Unix epoch. When queried, it converts UTC to the client session's timezone. Plain `TIMESTAMP` discards timezone context, causing severe bugs during daylight saving time shifts.

### Q15: What is a `CHECK` constraint and where is it evaluated?
**Answer:** A `CHECK` constraint is a declarative integrity rule evaluated by the database storage engine in C/C++ before any `INSERT` or `UPDATE` is allowed to write to memory pages. It provides a defense-in-depth guarantee that cannot be bypassed by buggy application code.

### Q16: What happens if an application leaks JDBC connections without closing them?
**Answer:** The connection pool's available connections are exhausted. Subsequent threads attempting to acquire a connection block until `connectionTimeout` expires, throwing `SQLTransientConnectionException`. Once all application threads hang, the entire backend service halts.

### Q17: What does `DEFAULT CURRENT_TIMESTAMP` do during an `INSERT` statement?
**Answer:** If the `INSERT` statement omits the timestamp column, the database engine automatically calls the system clock to populate the column with the current transaction start timestamp at the database layer.

### Q18: What is the purpose of `pg_stat_activity` in PostgreSQL and `PROCESSLIST` in MySQL?
**Answer:** They are real-time administrative system views that show active client connections, client IP addresses, current connection states (`idle`, `active`, `idle in transaction`), and the exact SQL text currently executing.

### Q19: What is the risk of an "idle in transaction" connection in PostgreSQL?
**Answer:** A connection that executed `BEGIN;` and some queries but never called `COMMIT` or `ROLLBACK` holds row and table locks open. More critically, it holds open a snapshot transaction ID (`xmin`), preventing `VACUUM` from cleaning up dead tuples across the entire database, causing catastrophic table bloat.

### Q20: What is the recommended formula for sizing a database connection pool?
**Answer:**
$$\text{Max Pool Size} = (\text{CPU Cores} \times 2) + \text{Disk Spindles}$$
For modern SSDs with negligible seek latency, an effective pool size for an 8-core server is typically between 16 and 25 connections.

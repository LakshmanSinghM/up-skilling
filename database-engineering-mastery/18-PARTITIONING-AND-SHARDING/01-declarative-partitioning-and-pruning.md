# 01. Native Declarative Partitioning & Partition Pruning

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Design and implement **Range**, **List**, and **Hash Partitioning** in PostgreSQL 16+ and MySQL 8.4 LTS.
- Verify **Partition Pruning** in `EXPLAIN ANALYZE` query execution plans.
- Drop multi-gigabyte historical partitions in $< 1\text{ms}$ with zero table bloat using `DETACH PARTITION` and `DROP TABLE`.
- Formulate constraints on Primary Keys in partitioned tables.

---

## 2. Declarative Partitioning Strategies

Partitioning splits a logically single large table into multiple physical sub-tables on disk:

```mermaid
flowchart TD
    Logical["Logical Orders Table\n(Client queries: SELECT * FROM orders)"]
    
    subgraph Partitions["Physical Partition Tables on Disk"]
        P2024["orders_2024\n(FOR VALUES FROM '2024-01-01' TO '2025-01-01')"]
        P2025["orders_2025\n(FOR VALUES FROM '2025-01-01' TO '2026-01-01')"]
        P2026["orders_2026\n(FOR VALUES FROM '2026-01-01' TO '2027-01-01')"]
    end

    Logical --> P2024 & P2025 & P2026
```

### Partitioning Types:
1. **Range Partitioning**: Rows mapped based on numeric or date ranges (`created_at`, `order_date`).
2. **List Partitioning**: Rows mapped based on discrete explicit value sets (`country_code IN ('US', 'CA')`).
3. **Hash Partitioning**: Rows mapped by modulus hashing on a key (`MODULUS 4 REMAINDER 0..3`).

> [!CRITICAL]
> **The Primary Key Constraint Rule in Partitioned Tables**:
> In both PostgreSQL and MySQL, if a partitioned table has a `PRIMARY KEY` or `UNIQUE` constraint, **the partition key column MUST be included in the primary key**!
> *Why?* Each partition is an independent physical B+Tree. Without the partition key in the PK, the database would have to search every single partition across disk to enforce uniqueness on an `INSERT`.

---

## 3. PostgreSQL 16+ Implementation

```sql
-- 1. Create root partitioned table by Range
CREATE TABLE orders (
    order_id        BIGINT GENERATED ALWAYS AS IDENTITY,
    customer_id     BIGINT NOT NULL,
    order_date      DATE NOT NULL,
    total_amount    NUMERIC(12, 2) NOT NULL,
    status          VARCHAR(30) NOT NULL,
    PRIMARY KEY (order_id, order_date) -- Mandatory: partition key in PK!
) PARTITION BY RANGE (order_date);

-- 2. Create physical partition tables
CREATE TABLE orders_2025 PARTITION OF orders
    FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');

CREATE TABLE orders_2026 PARTITION OF orders
    FOR VALUES FROM ('2026-01-01') TO ('2027-01-01');

-- 3. Default catch-all partition
CREATE TABLE orders_default PARTITION OF orders DEFAULT;

-- 4. Create indexes on root table (PostgreSQL automatically propagates to all partitions!)
CREATE INDEX idx_orders_customer ON orders(customer_id);
```

---

## 4. Partition Pruning: Zero-I/O Query Optimization

When a query filters on the partition key, the Cost-Based Optimizer executes **Partition Pruning**: it inspects the partition boundaries and **completely skips scanning irrelevant partition files**!

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders 
WHERE order_date >= '2026-03-01' AND order_date < '2026-04-01';
```

### Plan Output:
```text
Seq Scan on orders_2026 orders (cost=0.00..25.10 rows=40 width=48)
  Filter: ((order_date >= '2026-03-01'::date) AND (order_date < '2026-04-01'::date))
```
*Note*: `orders_2024`, `orders_2025`, and `orders_default` are **completely omitted from the execution tree**!

---

## 5. Instant Zero-Downtime Data Eviction

In a standard 100M row table, deleting 20 million rows from 2022 requires:
`DELETE FROM orders WHERE order_date < '2023-01-01';`
- This takes 45 minutes, writes 30 GB of WAL records, causes severe lock contention, and leaves the table heavily bloated with dead tuples.

With Partitioning, data eviction takes **$0.5\text{ milliseconds}$**:
```sql
-- Step 1: Detach partition atomically (zero table lock contention!)
ALTER TABLE orders DETACH PARTITION orders_2022 CONCURRENTLY;

-- Step 2: Drop the standalone physical table directly
DROP TABLE orders_2022;
```
All disk space is immediately reclaimed by the OS with zero vacuum bloat!

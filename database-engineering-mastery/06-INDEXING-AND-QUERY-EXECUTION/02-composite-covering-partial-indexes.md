# 02. Composite, Covering, Partial & Expression Indexes

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Apply the **Leftmost Prefix Rule** to design multi-column composite indexes that serve multiple distinct queries.
- Measure and calculate **Index Selectivity** and **Cardinality** to predict optimizer index adoption.
- Design high-performance **Covering Indexes** using the `INCLUDE` clause to achieve **Index-Only Scans** (zero heap reads).
- Construct **Partial / Filtered Indexes** to reduce index disk footprint by $> 90\%$ on skewed status distributions.
- Implement **Expression / Functional Indexes** to accelerate computations like case-insensitive lookups and date truncations.

---

## 2. Composite Indexes & The Leftmost Prefix Rule

A composite index contains multiple columns:
```sql
CREATE INDEX idx_orders_customer_status_date ON orders(customer_id, status, created_at);
```

### The Phonebook Analogy
Think of a physical phonebook organized by `(Last_Name, First_Name, City)`:
- You can instantly find someone if you know `Last_Name = 'Smith'`.
- You can instantly find someone if you know `Last_Name = 'Smith' AND First_Name = 'John'`.
- You **CANNOT** use the alphabetical structure if you only search by `First_Name = 'John'` or `City = 'Dallas'` without knowing the last name!

```mermaid
flowchart TD
    subgraph CompositeStructure["Composite B+Tree Keys: (Col A, Col B, Col C)"]
        K1["(10, 'ACTIVE', '2026-01-01')"]
        K2["(10, 'ACTIVE', '2026-01-15')"]
        K3["(10, 'PENDING', '2026-01-10')"]
        K4["(25, 'CANCELLED', '2026-02-01')"]
        K5["(50, 'ACTIVE', '2026-01-05')"]
    end

    Q1["WHERE customer_id = 10"] -->|Matches Leftmost Prefix| K1
    Q2["WHERE customer_id = 10 AND status = 'ACTIVE'"] -->|Matches 2 Prefixes| K1
    Q3["WHERE status = 'ACTIVE'"] -->|Violates Leftmost Prefix: FULL SCAN REQUIRED!| FullScan["Full Table Scan"]
```

### The Range Predicate Rule
When a query contains an equality predicate (`=`) and a range predicate (`<`, `>`, `BETWEEN`, `LIKE 'A%'`), the B+Tree can only utilize index ordering up to the **first range column**.
- Query: `WHERE customer_id = 10 AND status = 'ACTIVE' AND created_at >= '2026-01-01'`
  - Optimal index order: `(customer_id, status, created_at)`.
- Query: `WHERE customer_id = 10 AND created_at >= '2026-01-01' AND status = 'ACTIVE'`
  - If index is `(customer_id, created_at, status)`, the engine seeks `customer_id`, scans the range on `created_at`, but must filter `status` row-by-row because sibling leaf entries are sorted by `created_at`, not `status`!

---

## 3. Index Selectivity & Cardinality

Database cost-based optimizers decide whether to use an index based on **Selectivity**:
$$\text{Selectivity} = \frac{\text{Distinct Values}}{\text{Total Rows}} = \frac{\text{Cardinality}}{N}$$

- **High Selectivity ($\approx 1.0$)**: Unique columns like `uuid`, `user_id`, `email`. Excellent for B+Tree seeks.
- **Low Selectivity ($\approx 0.001$)**: Boolean columns (`is_deleted`), status flags (`status IN ('PENDING', 'PROCESSED')`).
- If an index lookup returns more than **$5\% \text{ to } 15\%$** of the total table rows, the database optimizer will deliberately choose a **Sequential Table Scan** instead of an index seek.
  - *Why?* Reading 150,000 scattered heap blocks via random disk I/O is much slower than reading 200,000 sequential disk blocks in a single sweep!

---

## 4. Covering Indexes & Index-Only Scans (`INCLUDE` Clause)

In standard index execution:
1. Engine traverses B+Tree to find the index key.
2. Engine extracts the `TID` (PostgreSQL) or `Primary Key` (MySQL).
3. Engine performs a **Heap / Clustered Table Lookup** to fetch the remaining columns requested in `SELECT`.

An **Index-Only Scan** eliminates step 3 completely by storing non-search columns in the index itself!

```sql
-- PostgreSQL 11+ Covering Index Syntax
CREATE INDEX idx_users_email_covering 
ON users(email) 
INCLUDE (first_name, last_name, is_verified);
```

```mermaid
flowchart LR
    subgraph TraditionalLookup["Standard Index Scan (2-Hop)"]
        T1["Index Leaf (email)"] -->|"TID (Heap Fetch)"| T2["Heap Page (Extract first_name, last_name)"]
    end

    subgraph IndexOnlyScan["Covering Index: Zero Heap I/O"]
        C1["Covering Index Leaf\nKey: email\nPayload: first_name, last_name, is_verified"]
        C1 -->|"Direct Return to Client (0 Heap Reads!)"| Client["API Response"]
    end
```

### Why use `INCLUDE` instead of a 4-column composite index?
- Columns in the key part `(A, B)` participate in B+Tree tree rebalancing, node splits, and sorting constraints.
- Columns in `INCLUDE (C, D)` are stored **only on leaf pages** as unindexed payload.
- This keeps internal branch nodes small, preserving high **fanout** and low tree height!

---

## 5. Partial / Filtered Indexes

In enterprise applications, data is often heavily skewed. For instance:
- $98\%$ of orders have `status = 'DELIVERED'`.
- Only $2\%$ have `status = 'PENDING'`.

Indexing all 50 million rows wastes 2 GB of RAM and slowing down every write. A **Partial Index** indexes only the active subset:

```sql
-- PostgreSQL Partial Index
CREATE INDEX idx_orders_unprocessed 
ON orders(customer_id, created_at) 
WHERE status = 'PENDING';
```

### Benefits:
1. **Size**: Index is $98\%$ smaller (e.g., 20 MB instead of 2 GB).
2. **Buffer Cache**: The entire index fits into L3 CPU cache or RAM buffer pool.
3. **Write Speed**: Updates to delivered orders don't touch this index at all!

---

## 6. Functional & Expression Indexes

When a query applies an expression or function to a column, standard indexes cannot be used because the index stores the raw column value, not the computed result:

```sql
-- Will NOT use an index on email!
SELECT * FROM users WHERE LOWER(email) = 'alex.wright@example.com';
```

### Solution: Expression Index
```sql
-- PostgreSQL / MySQL 8.0 Functional Index
CREATE INDEX idx_users_lower_email ON users(LOWER(email));
```

Now, queries matching `WHERE LOWER(email) = ?` hit the B+Tree directly.

---

## 7. PostgreSQL vs. MySQL Implementation Summary

| Index Feature | PostgreSQL 16+ | MySQL 8.4 LTS (InnoDB) |
| :--- | :--- | :--- |
| **Covering Index** | Supported via `INCLUDE (...)` | Emulated by adding columns to composite index or secondary index covering PK |
| **Partial Index** | Supported natively: `WHERE <predicate>` | Not supported natively (can emulate with generated virtual column + unique index) |
| **Functional Index** | Supported: `CREATE INDEX ... ON tbl (func(col))` | Supported (MySQL 8.0+): `CREATE INDEX ... ON tbl ((func(col)))` |
| **Visibility Map Check** | Required for Index-Only Scans (vacuumed pages) | Not needed; reads directly from secondary index leaf |

---

## 8. Java / Spring Boot 3 JPA Implementation

```java
package com.example.dbmastery.indexing.repository;

import com.example.dbmastery.indexing.domain.Order;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;
import java.util.List;

@Repository
public interface OrderRepository extends JpaRepository<Order, Long> {

    // Hits: idx_orders_customer_status_date (customer_id, status, created_at)
    @Query("""
        SELECT o FROM Order o 
        WHERE o.customerId = :customerId 
          AND o.status = :status 
        ORDER BY o.createdAt DESC
    """)
    List<Order> findRecentCustomerOrders(
        @Param("customerId") Long customerId, 
        @Param("status") String status
    );

    // Hits Partial Index: WHERE status = 'PENDING'
    @Query(value = """
        SELECT * FROM orders 
        WHERE status = 'PENDING' 
        ORDER BY created_at ASC 
        LIMIT :limit
    """, nativeQuery = true)
    List<Order> findPendingOrdersForWorker(@Param("limit") int limit);
}
```

---

## 9. Common Pitfalls & Anti-Patterns
1. **Indexing Low-Cardinality Booleans**: Adding an index on `is_active` across 10M rows where $95\%$ are active is completely useless.
2. **Leading Wildcards in LIKE**: `WHERE name LIKE '%smith'` bypasses the B+Tree because the prefix is unknown. (Use `pg_trgm` or GIN for substring search).
3. **Implicit Type Casting**: Querying `WHERE phone_number = 1234567890` when `phone_number` is `VARCHAR` causes PostgreSQL to wrap the column in `CAST(phone_number AS BIGINT)`, silently invalidating the B+Tree index!

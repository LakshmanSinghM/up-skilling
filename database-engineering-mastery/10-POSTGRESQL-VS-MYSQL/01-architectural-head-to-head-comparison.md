# 01. PostgreSQL vs. MySQL: Head-to-Head Architectural Comparison

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Contrast the core architectural models of PostgreSQL 16+ and MySQL 8.4 LTS across storage, memory, MVCC, and execution engines.
- Evaluate the physical disk I/O differences between **Heap Storage** (PostgreSQL) and **Index-Organized Clustered Storage** (MySQL InnoDB).
- Analyze the concurrency and resource footprints of PostgreSQL's **Multi-Process** architecture vs. MySQL's **Multi-Threaded** architecture.
- Compare query optimizer capabilities, including Hash Joins, Merge Joins, and JIT compilation.

---

## 2. Comprehensive Architectural Comparison Matrix

| Architectural Dimension | PostgreSQL 16+ | MySQL 8.4 LTS (InnoDB) |
| :--- | :--- | :--- |
| **Storage Model** | **Heap Table**: Rows stored unordered in data pages. Pointers via Tuple ID (`TID` = Block, Offset). | **Clustered Index**: Table IS the Primary Key B+Tree. Secondary indexes point to PK. |
| **Concurrency Process Model**| **Multi-Process**: One OS process per connection (Postmaster forks backend worker). | **Multi-Threaded**: Single process (`mysqld`) with one thread per client connection. |
| **Default Isolation Level** | `READ COMMITTED` | `REPEATABLE READ` |
| **MVCC Implementation** | **In-Heap Multi-Versioning**: Old and new tuple versions live in table heap pages (`xmin`, `xmax`). | **Rollback Segments**: Live row in clustered leaf; historical versions stored in **Undo Log**. |
| **Garbage Collection** | Asynchronous **`VACUUM` / autovacuum** cleans dead tuples and updates FSM/VM. | Asynchronous **Purge Threads** free Undo Log pages when transactions commit. |
| **Buffer Cache Model** | **Double-Buffering**: `shared_buffers` ($25\%$ RAM) + Linux Kernel Page Cache. | **Direct I/O (`O_DIRECT`)**: `innodb_buffer_pool_size` ($75\% - 80\%$ RAM) manages its own cache. |
| **Join Algorithms Supported**| **Nested Loop**, **Hash Join**, **Merge Join**. | **Nested Loop**, **Block Nested Loop**, **Hash Join** (Added in 8.0 for equality joins; no Merge Join). |
| **Index Types Supported** | B+Tree, Hash, GIN, GiST, BRIN, SP-GiST. | B+Tree, Full-Text, Spatial (R-Tree). |
| **Partial / Filtered Indexes**| **Native**: `CREATE INDEX ... WHERE <condition>`. | **Not Native**: Requires virtual generated column workarounds. |
| **Covering Indexes** | Native via `INCLUDE (col1, col2)`. | Supported via composite secondary index. |
| **Semi-Structured Data** | Native **JSONB** (binary decomposition, indexed via GIN). | Native **JSON** (binary format, functional/virtual column indexes). |
| **SQL Standards & Features** | Highly compliant with ANSI SQL:2023, CTEs, Windowing, DDL Transactions. | Pragmatic ANSI compliance; DDL statements are **not transactional** (auto-commit). |
| **Extensibility** | Massive ecosystem (PostGIS, TimescaleDB, pgvector, Citus). | Limited pluggable engine APIs; no dynamic custom data types or operators. |

---

## 3. Deep Dive: Heap Table vs. Clustered Index

```mermaid
flowchart TD
    subgraph PostgresHeap["PostgreSQL Heap Model"]
        P_Insert["1. INSERT: Append to any page with free space (Fast!)."]
        P_Lookup["2. PRIMARY KEY LOOKUP: Traverse PK B+Tree -> Fetch Heap Block (2 Steps)."]
        P_SecLookup["3. SECONDARY LOOKUP: Traverse Sec B+Tree -> Fetch Heap Block directly (2 Steps)."]
        P_Update["4. UPDATE: Write new tuple to heap. If HOT applies, zero index updates! If not, update ALL secondary indexes."]
    end

    subgraph MySQLClustered["MySQL InnoDB Clustered Model"]
        M_Insert["1. INSERT: Must insert into sorted PK order. If random (UUID), causes 50% Page Splits!"]
        M_Lookup["2. PRIMARY KEY LOOKUP: Traverse PK B+Tree -> Row is IN THE LEAF! (1 Step - Fastest!)."]
        M_SecLookup["3. SECONDARY LOOKUP: Traverse Sec Tree -> Get PK -> Traverse PK Tree (Bookmark Lookup - 2 Tree Seeks)."]
        M_Update["4. UPDATE: In-place update if size fits. Secondary indexes untouched unless indexed column modified!"]
    end
```

### The Uber Case Study (Why Uber Migrated from Postgres to MySQL):
In 2016, Uber published a widely-read engineering post detailing their migration from PostgreSQL to MySQL:
- **The Problem**: Uber had tables with 20 secondary indexes on high-frequency driver location updates.
- **In PostgreSQL**: Whenever a driver's coordinate updated, because the coordinate column was indexed, **HOT optimization could not be used**. PostgreSQL wrote a new tuple into the heap and had to add a new pointer to **all 20 secondary indexes**, causing catastrophic write amplification, table bloat, and replication lag.
- **In MySQL InnoDB**: Because secondary indexes store the Primary Key value (which did not change), updating the driver coordinate modified the row in-place inside the clustered index leaf. **None of the other 19 secondary indexes were touched at all**!

---

## 4. Concurrency Model: Process vs. Thread

```mermaid
flowchart LR
    subgraph PG_Proc["PostgreSQL Multi-Process"]
        PM["Postmaster (Main)"] --> P1["Backend 1 (10MB RAM)"]
        PM --> P2["Backend 2 (10MB RAM)"]
        PM --> P3["Backend 3 (10MB RAM)"]
    end

    subgraph MY_Thread["MySQL Multi-Threaded"]
        MS["mysqld (Process)"] --> T1["Worker Thread 1 (512KB Stack)"]
        MS --> T2["Worker Thread 2 (512KB Stack)"]
        MS --> T3["Worker Thread 3 (512KB Stack)"]
    end
```

### Consequences:
1. **Connection Overhead**: MySQL handles 1,000 to 2,000 concurrent client connections with moderate thread overhead. PostgreSQL struggles beyond 300–500 direct connections because each connection is a separate Linux process with its own address space, requiring **PgBouncer** connection pooling in production.
2. **Crash Resilience**: If a thread encounters a catastrophic memory fault in MySQL, the entire `mysqld` server crashes. In PostgreSQL, a crashing backend process is isolated by the OS kernel, though Postmaster will safely restart all backends to reset shared memory.

---

## 5. DDL Transactions: The PostgreSQL Superpower

In PostgreSQL, DDL operations (`CREATE TABLE`, `ALTER TABLE`, `DROP TABLE`, `CREATE INDEX`) are **fully transactional**:
```sql
-- PostgreSQL: Entire migration rolls back cleanly on error!
BEGIN;
ALTER TABLE users ADD COLUMN phone_number VARCHAR(20);
UPDATE users SET phone_number = 'UNKNOWN';
ALTER TABLE users ALTER COLUMN phone_number SET NOT NULL;
-- If any step fails, the entire transaction rolls back!
COMMIT;
```

In MySQL:
- DDL statements issue an **implicit `COMMIT`** immediately before and after execution!
- If your migration fails halfway through, your database is left in a **half-migrated broken state** that must be repaired manually.

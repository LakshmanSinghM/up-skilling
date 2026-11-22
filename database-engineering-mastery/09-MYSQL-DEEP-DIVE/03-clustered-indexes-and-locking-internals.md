# 03. InnoDB Clustered Indexes & Locking Engine Internals

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain why every MySQL InnoDB table is physically an **Index-Organized Table (Clustered Index)**.
- Trace the secondary index lookup execution path (Bookmark Lookup / Secondary Seek).
- Explain why using random UUIDv4 primary keys causes catastrophic page splits and B+Tree fragmentation in InnoDB.
- Identify the four InnoDB lock types: **Record Locks**, **Gap Locks**, **Next-Key Locks**, and **Insert Intention Locks**.
- Diagnose deadlocks and lock contention using `performance_schema.data_locks` and `SHOW ENGINE INNODB STATUS`.

---

## 2. The Clustered Index: Table as an Index

In MySQL InnoDB, tables **do not exist** as independent heap files. Instead, the table data is physically embedded directly inside the leaf nodes of the Primary Key B+Tree!

```mermaid
flowchart TD
    subgraph ClusteredPK["Primary Key B+Tree (The Entire Table)"]
        R["Root Node (Page 3)"]
        I1["Internal Node [1..100]"]
        I2["Internal Node [101..200]"]
        L1["Leaf Page 4\n[PK: 1 | Name: 'Alice' | Email: 'alice@x.com' | All Columns...]"]
        L2["Leaf Page 5\n[PK: 2 | Name: 'Bob' | Email: 'bob@x.com' | All Columns...]"]
        R --> I1 & I2
        I1 --> L1
        I2 --> L2
    end
```

### How InnoDB Determines the Clustered Key:
1. If an explicit `PRIMARY KEY` is declared, InnoDB uses it.
2. If no `PRIMARY KEY` is defined, InnoDB uses the first non-null `UNIQUE KEY`.
3. If neither exists, InnoDB creates a hidden 6-byte synthetic monotonic integer called **`GEN_CLUST_INDEX`**.
   - *Hazard*: `GEN_CLUST_INDEX` uses a cluster-wide global sequence lock. Multiple tables lacking primary keys share this single mutex, creating severe write bottlenecks! Always define an explicit Primary Key.

---

## 3. Secondary Index Pointers & The Bookmark Lookup

Secondary indexes do not store disk offsets. They store the **Primary Key value** as their pointer:

```mermaid
flowchart LR
    subgraph SecondarySeek["Secondary Index: idx_users_email"]
        S_Root["Root"] --> S_Leaf["Leaf Page\nKey: 'bob@x.com' -> Pointer: PK = 2"]
    end

    subgraph ClusteredSeek["Primary Key Clustered Tree"]
        C_Root["Root (Traverse PK = 2)"] --> C_Leaf["Leaf Page\nExtract: Name, Created_At, Balance"]
    end

    S_Leaf -->|"Bookmark Lookup / Double Seek"| C_Root
```

### Architectural Ramifications:
1. **Primary Key Size Matters**: If your primary key is a wide 36-character UUID string, that 36-byte string is duplicated across **every single secondary index on that table**!
2. **Covering Indexes Eliminate Hop 2**: If the query requests only columns contained in the secondary index (or the PK), InnoDB returns data directly from `idx_users_email` without touching the clustered index.

---

## 4. The UUIDv4 Disaster in InnoDB

When using auto-incrementing `BIGINT`, new rows are appended contiguously to the rightmost leaf page of the B+Tree. Pages fill to $15/16$ capacity with zero page splits.

When using random **UUIDv4**:
- Keys are scattered randomly across the entire key space.
- Rows are inserted into random pages throughout the 100 GB tree.
- When an existing 16 KB leaf page fills up, InnoDB is forced to execute an **InnoDB Page Split**:
  1. Allocates a new 16 KB page.
  2. Moves $50\%$ of the records from the old page to the new page.
  3. Updates parent routing nodes.
- **Consequences**:
  - Tables bloat to $200\%$ of their necessary size ($50\%$ empty space per page).
  - Buffer pool cache hit ratio plummets because every insert pulls a cold page from disk.
  - Disk write amplification spikes by $400\%$.

> [!TIP]
> **Production Recommendation**:
> If you require distributed UUIDs, use **UUIDv7** (RFC 9562) or **ULID**. These generate 128-bit identifiers where the most significant 48 bits represent a millisecond timestamp, preserving monotonic sequential B+Tree inserts while maintaining global uniqueness!

---

## 5. InnoDB Locking Engine: Record, Gap & Next-Key Locks

Under `REPEATABLE READ`, InnoDB prevents Phantom Reads during mutations using **Next-Key Locking**:

```mermaid
flowchart TD
    subgraph LockTypes["InnoDB Lock Spectrum"]
        RL["1. Record Lock\nLocks an exact index record.\nExample: SELECT * FROM t WHERE id = 10 FOR UPDATE (when id is UNIQUE)."]
        GL["2. Gap Lock\nLocks the gap BETWEEN index records (or before first / after last).\nPrevents any other transaction from INSERTing into the gap."]
        NKL["3. Next-Key Lock (Default)\nRecord Lock + Gap Lock on the space immediately preceding it.\nInterval: (prev_key, current_key]."]
        IIL["4. Insert Intention Lock\nA type of gap lock set prior to row insertion.\nMultiple transactions can insert into the same gap if inserting different keys!"]
    end
```

### Concrete Example:
Suppose an index on `age` has values: `[10, 20, 30]`.
- If Transaction 1 runs:
  ```sql
  SELECT * FROM users WHERE age = 20 FOR UPDATE;
  ```
  (Assuming `age` is a non-unique secondary index).
- InnoDB sets:
  - Next-Key Lock on `(10, 20]`
  - Gap Lock on `(20, 30)`
- *Result*: No other transaction can insert any user with age between `11` and `29` until Transaction 1 commits! This physically prevents phantom rows from appearing.

---

## 6. Inspecting Live Locks in MySQL 8.4 LTS

To inspect locks in real time without guessing:

```sql
SELECT 
    ENGINE_TRANSACTION_ID AS trx_id,
    OBJECT_SCHEMA,
    OBJECT_NAME AS table_name,
    INDEX_NAME,
    LOCK_TYPE,
    LOCK_MODE,
    LOCK_STATUS,
    LOCK_DATA
FROM performance_schema.data_locks;
```

To find transactions currently blocked by locks:
```sql
SELECT 
    r.trx_id AS requesting_trx_id,
    r.trx_mysql_thread_id AS requesting_thread,
    b.trx_id AS blocking_trx_id,
    b.trx_mysql_thread_id AS blocking_thread,
    w.requesting_engine_lock_id,
    w.blocking_engine_lock_id
FROM performance_schema.data_lock_waits w
JOIN performance_schema.innodb_trx r ON w.requesting_engine_transaction_id = r.trx_id
JOIN performance_schema.innodb_trx b ON w.blocking_engine_transaction_id = b.trx_id;
```

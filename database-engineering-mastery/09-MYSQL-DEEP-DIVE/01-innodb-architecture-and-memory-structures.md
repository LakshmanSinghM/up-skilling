# 01. MySQL Server Architecture & InnoDB Memory Structures

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain MySQL's two-tier architecture: the **SQL Layer** (Server) and the **Pluggable Storage Engine Layer** (InnoDB).
- Deconstruct the **InnoDB Buffer Pool** internal structure: Free List, Flush List, and the partitioned **LRU List (Young vs. Old sublists)**.
- Explain the role of the **Change Buffer**, **Adaptive Hash Index (AHI)**, and **Log Buffer**.
- Size and tune `innodb_buffer_pool_size` and `innodb_buffer_pool_instances` for high-throughput production servers.

---

## 2. MySQL Architecture: The Pluggable Storage Engine Model

MySQL separates connection management and SQL execution from physical disk storage:

```mermaid
flowchart TD
    Client["Client Applications\n(Java Spring Boot / HikariCP)"] -->|TCP Port 3306| ConnMgr["Connection / Thread Manager\n(Thread-per-client or Thread Pool)"]

    subgraph SQLLayer["MySQL Server (SQL Layer)"]
        Parser["Parser & Lexer"]
        Optimizer["Cost-Based Optimizer (CBO)"]
        Cache["Table Metadata Cache"]
        Binlog["Binary Log (Binlog)"]
    end

    subgraph EngineLayer["Pluggable Storage Engine Interface"]
        InnoDB["InnoDB (Default ACID / Clustered)"]
        Memory["Memory / Heap Engine"]
        CSV["CSV Engine"]
        Archive["Archive Engine"]
    end

    ConnMgr --> Parser
    Parser --> Optimizer
    Optimizer --> Binlog
    Optimizer -->|Handler API Calls| InnoDB
```

Unlike PostgreSQL (which uses a multi-process architecture), MySQL uses a **single multi-threaded process (`mysqld`)**:
- Each client connection is handled by a dedicated thread.
- Thread switching is lighter than process context switching, but a runaway memory leak or crash inside one storage engine terminates the entire `mysqld` process.

---

## 3. InnoDB In-Memory Structures

The InnoDB storage engine maintains four critical RAM structures:

```mermaid
flowchart TD
    subgraph InnoDBRAM["InnoDB In-Memory Structures (innodb_buffer_pool)"]
        subgraph BP["1. Buffer Pool (16 KB Page Cache)"]
            FL["Flush List (Dirty Pages sorted by oldest LSN)"]
            Free["Free List (Available clean frames)"]
            LRU["LRU List (Midpoint Insertion Strategy)\n- Young Sublist (5/8)\n- Old Sublist (3/8)"]
        end
        CB["2. Change Buffer\n(Buffers async secondary index writes)"]
        AHI["3. Adaptive Hash Index (AHI)\n(Automated in-memory hash index for hot B+Tree pages)"]
        LB["4. Log Buffer\n(Redo log cache before disk fsync)"]
    end

    BP <--> Disk[("Disk Storage (.ibd Tablespaces)")]
    LB --> RedoLog[("Redo Log on Disk (ib_logfile)")]
```

---

## 4. The Buffer Pool LRU Midpoint Strategy

In standard LRU (Least Recently Used) caching, reading a 100 GB table with a `SELECT *` sweeps through the cache, completely evicting hot, frequently queried rows.

InnoDB solves this using a **Partitioned LRU List**:
- The list is divided at the midpoint:
  - **Young Sublist** (New Pages): Upper $\approx 62.5\%$ ($5/8$).
  - **Old Sublist** (Cold Pages): Lower $\approx 37.5\%$ ($3/8$).
- When a page is read from disk, it is inserted at the **head of the Old Sublist** (the midpoint), NOT the head of the Young sublist!
- **The Probation Period (`innodb_old_blocks_time`)**:
  - If the page is accessed only once (e.g. during a full table scan), it stays in the Old sublist and quickly drops off the tail and out of memory.
  - Only if the page is accessed again after `innodb_old_blocks_time` (default: 1,000 milliseconds) is it promoted to the head of the Young Sublist!
- *Result*: Table scans and analytical queries **never evict hot OLTP transactional data** from the buffer pool!

---

## 5. Auxiliary Memory Structures

### A. The Change Buffer
- Modifying secondary indexes involves random disk I/O.
- If the secondary index page is not currently in the Buffer Pool, InnoDB does not read it from disk immediately.
- Instead, it logs the change in the in-memory **Change Buffer**.
- Later, when the page is read into RAM by another query or during a background master merge, the changes are applied in bulk!

### B. Adaptive Hash Index (AHI)
- If InnoDB notices that certain B+Tree leaf pages are queried continuously with equality predicates (`WHERE id = ?`), it automatically builds an in-memory hash table mapping the index keys directly to the memory address of the 16KB page.
- This bypasses B+Tree branch traversals entirely, upgrading $\mathcal{O}(\log N)$ index seeks to $\mathcal{O}(1)$ direct pointer lookups!

### C. Log Buffer
- Holds Redo Log records in memory before flushing them to disk.
- Governed by `innodb_log_buffer_size` (default: 16 MB).
- Flushed to disk every second, on transaction commit, or when $50\%$ full.

---

## 6. Sizing & Tuning Parameters for Production

```ini
# my.cnf (MySQL 8.4 LTS Production Configuration)

[mysqld]
# 1. Allocate 70% to 80% of dedicated server RAM to Buffer Pool
innodb_buffer_pool_size = 24G

# 2. Divide Buffer Pool into multiple instances to eliminate mutex lock contention
# Rule: 1 instance per 1-2 GB of buffer pool size
innodb_buffer_pool_instances = 16

# 3. Size Log Buffer
innodb_log_buffer_size = 64M

# 4. Old blocks probation time (prevents table scans from polluting cache)
innodb_old_blocks_time = 1000

# 5. Dedicated background I/O threads
innodb_read_io_threads = 8
innodb_write_io_threads = 8
```

---

## 7. Inspecting Buffer Pool Status via SQL

```sql
-- Check Buffer Pool hit ratio (Target: > 99.5%)
SHOW ENGINE INNODB STATUS\G

-- Or query the Information Schema directly:
SELECT 
    POOL_ID,
    POOL_SIZE AS total_pages,
    FREE_BUFFERS AS free_pages,
    DATABASE_PAGES AS data_pages,
    OLD_DATABASE_PAGES AS old_pages,
    DIRTY_PAGES AS dirty_pages
FROM information_schema.INNODB_BUFFER_POOL_STATS;
```

# 03. WAL, Checkpoints, VACUUM & Table Bloat Engineering

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain Write-Ahead Logging (WAL) mechanics, Log Sequence Numbers (LSN), and Full Page Writes (FPW).
- Describe the checkpoint cycle and tune `max_wal_size` and `checkpoint_completion_target` to eliminate disk I/O spikes.
- Differentiate between standard non-blocking **`VACUUM`** and intrusive **`VACUUM FULL`**.
- Tune PostgreSQL **Autovacuum** parameters to prevent catastrophic table and index bloat.
- Leverage the **Heap-Only Tuple (HOT)** optimization to achieve zero-index-overhead updates.
- Prevent the catastrophic **Transaction ID (XID) Wraparound** shutdown.

---

## 2. Write-Ahead Logging (WAL) & Crash Recovery

PostgreSQL enforces the fundamental ACID durability rule: **No data page can be written to physical disk until the WAL record describing that change has been written and flushed to disk (`fsync`)**.

```mermaid
flowchart TD
    Client["Client Transaction"] -->|1. Mutate Row| RAM["shared_buffers (Page marked DIRTY)"]
    RAM -->|2. Write Delta Record| WAL_BUF["wal_buffers in RAM"]
    Client -->|3. COMMIT| Engine["PostgreSQL Engine"]
    Engine -->|4. fsync()| WAL_DISK[("pg_wal/ 16MB Segment Files (Disk)")]
    WAL_DISK -->|5. fsync ACK| Engine
    Engine -->|6. OK!| Client

    subgraph Checkpoint["Asynchronous Checkpoint Process"]
        CP["Checkpointer Thread"] -->|Smoothly flushes Dirty Pages| HeapDisk[("Table Data Files on Disk")]
    end
```

### Log Sequence Number (LSN)
- Every byte written to WAL has a 64-bit monotonic offset called the **LSN** (e.g., `0/16B3840`).
- Every 8KB page header stores `pd_lsn` (the LSN of the latest WAL record that touched it).
- **Crash Recovery Rule**: During recovery after power failure, PostgreSQL compares the page's `pd_lsn` with the WAL records. Any WAL record with an $\text{LSN} > \text{page } pd\_lsn$ is **replayed** to restore complete database integrity!

### Full Page Writes (FPW)
- Filesystems typically write in 4 KB blocks, while PostgreSQL writes 8 KB pages.
- If the operating system or server crashes halfway through writing an 8 KB page, the page is left corrupted (**Torn Page**).
- To recover from torn pages, PostgreSQL enables `full_page_writes = on` by default: the **entire 8 KB page image** is written to WAL the very first time that page is modified after a checkpoint!

---

## 3. Table Bloat: Why PostgreSQL Tables Expand

Because PostgreSQL MVCC creates new tuple versions rather than updating in place:
1. Every `DELETE` leaves a dead tuple marked with `xmax`.
2. Every `UPDATE` leaves a dead old tuple and writes a new live tuple.
3. Over time, tables and indexes accumulate millions of dead tuples (**Table Bloat** and **Index Bloat**).

```mermaid
flowchart LR
    subgraph PageBloat["8 KB Page Suffering from Bloat"]
        D1["Dead Tuple (Deleted)"]
        L1["Live Tuple"]
        D2["Dead Tuple (Updated)"]
        L2["Live Tuple"]
        D3["Dead Tuple (Deleted)"]
    end
    PageBloat -->|"Sequential Scan reads 5 tuples to find only 2 live ones!"| SlowQuery["Degraded Query Performance & Wasted RAM Cache"]
```

---

## 4. `VACUUM` vs. `VACUUM FULL`

| Feature | Standard `VACUUM` | `VACUUM FULL` |
| :--- | :--- | :--- |
| **Lock Acquired** | `ShareUpdateExclusiveLock` (Allows concurrent `SELECT`, `INSERT`, `UPDATE`, `DELETE`) | `AccessExclusiveLock` (**Blocks ALL reads and writes!**) |
| **Space Reclamation** | Marks dead tuple slots as free in the **Free Space Map (FSM)**. Space is reused by future `INSERT`s. | Rewrites the entire table into a new physical file on disk. |
| **OS Disk Space Returned** | **NO** (except if trailing pages at the very end of the file are empty). | **YES** (disk space is immediately freed to OS). |
| **Index Handling** | Scans and cleans dead pointers from secondary indexes. | Rebuilds all indexes completely from scratch. |
| **Production Suitability** | Safe to run in production 24/7 (handled by autovacuum). | **Hazardous** in production; causes service downtime! (Use `pg_repack` instead). |

---

## 5. Tuning Autovacuum for High-Write Systems

By default, PostgreSQL's autovacuum settings are tuned for tiny hobby servers from 15 years ago. On high-throughput production databases, autovacuum falls behind, causing massive table bloat.

### The Trigger Formula
Autovacuum runs on a table when:
$$\text{Dead Tuples} \ge \text{autovacuum\_vacuum\_threshold} + (\text{autovacuum\_vacuum\_scale\_factor} \times \text{Total Tuples})$$

Default settings:
- `autovacuum_vacuum_threshold = 50`
- `autovacuum_vacuum_scale_factor = 0.2` ($20\%$)

> [!WARNING]
> On a table with 100,000,000 rows, a $20\%$ scale factor means autovacuum will **NOT** run until **20,000,000 rows are deleted or updated**! By that time, the table has bloated by tens of gigabytes!

### Production-Tuned Configuration (`postgresql.conf`):
```ini
# Run autovacuum more aggressively
autovacuum = on
autovacuum_max_workers = 5
autovacuum_naptime = 15s

# Reduce scale factor to 5% or 2%
autovacuum_vacuum_scale_factor = 0.05
autovacuum_analyze_scale_factor = 0.02

# Eliminate throttle bottlenecks (Crucial for modern NVMe SSDs!)
# Default is 20ms delay and 200 cost limit (deliberately throttles vacuum to 10 MB/s!)
autovacuum_vacuum_cost_delay = 2ms
autovacuum_vacuum_cost_limit = 2000

# Table-specific override for ultra-high-write tables (e.g., queues, sessions)
-- ALTER TABLE active_sessions SET (
--     autovacuum_vacuum_scale_factor = 0.01,
--     autovacuum_vacuum_cost_delay = 0
-- );
```

---

## 6. Heap-Only Tuples (HOT) Optimization

Normally, updating a row requires adding a new entry to **every single index** on that table, because the new tuple lives at a new physical `(Block, Offset)` address.

PostgreSQL created **HOT (Heap-Only Tuple)** to eliminate index update overhead:
- **Condition 1**: The new tuple must fit inside the **exact same 8 KB page** as the old tuple (requires sufficient free space, tuned via `fillfactor`).
- **Condition 2**: **None** of the columns indexed by secondary indexes are modified by the `UPDATE`.

```mermaid
flowchart LR
    subgraph HOTMechanism["Heap-Only Tuple (HOT) Link"]
        Index["Index B+Tree Leaf\nPoints to: (Page 5, LinePointer 1)"]
        LP1["Line Pointer 1 (Heap)"]
        T1["Old Tuple Version 1\n(xmax = Tx 102, HOT-updated)"]
        LP2["Line Pointer 2 (Heap)"]
        T2["New Tuple Version 2\n(xmin = Tx 102)"]
    end

    Index --> LP1
    LP1 --> T1
    T1 -->|"HOT pointer inside same page"| LP2
    LP2 --> T2
```
*Result*: The secondary indexes are **not touched at all**! This provides a $3\times\text{ to }5\times$ write throughput speedup on frequently updated tables.

To encourage HOT updates, configure a table's `fillfactor`:
```sql
-- Leaves 20% free space in every page for future HOT updates
ALTER TABLE accounts SET (fillfactor = 80);
```

---

## 7. The Transaction ID (XID) Wraparound Catastrophe

PostgreSQL transaction IDs ($XID$) are 32-bit unsigned integers, providing $2^{32} \approx 4.29 \text{ billion}$ transactions.
- Because comparisons use modular arithmetic, at any given time, past transactions are visible only within a window of 2 billion transactions.
- If a database runs for months or years without freezing old XIDs, it approaches the **2 billion transaction limit**.
- If the threshold is crossed without freezing, PostgreSQL **shuts down completely and refuses all writes** to prevent silent data corruption!
- *Defense*: Autovacuum automatically performs **Freeze Vacuums** (`autovacuum_freeze_max_age = 200000000`), converting old XIDs into `FrozenTransactionId` (value 2), resetting their age to infinity.

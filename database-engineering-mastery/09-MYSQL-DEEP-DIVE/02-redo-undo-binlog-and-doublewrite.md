# 02. InnoDB Logging Architecture: Redo, Undo, Binlog & Doublewrite Buffer

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Trace the distinct roles of MySQL's three transaction logs: **Redo Log**, **Undo Log**, and **Binary Log (Binlog)**.
- Deconstruct the internal **Two-Phase Commit (2PC / XA)** between the Redo Log and Binlog to prevent replication drift.
- Evaluate the durability vs. latency trade-offs of **`innodb_flush_log_at_trx_commit`** ($0, 1, 2$).
- Explain how the **Doublewrite Buffer** prevents torn-page corruption caused by OS 4 KB vs. InnoDB 16 KB page size mismatches.

---

## 2. The Three Transaction Logs Compared

```mermaid
flowchart TD
    subgraph ThreeLogs["The 3 MySQL Transaction Logs"]
        Redo["1. Redo Log (InnoDB Engine Level)\n- Physical-logical write-ahead log (WAL).\n- Guarantees ACID Durability across server crashes.\n- Writes in circular ring-buffer files (ib_logfile)."]
        Undo["2. Undo Log (InnoDB Engine Level)\n- Logical reverse-mutation log.\n- Guarantees ACID Atomicity (Rollback) & MVCC Historical Snapshots.\n- Stored in Undo Tablespaces, cleaned by Purge Thread."]
        Binlog["3. Binary Log / Binlog (MySQL Server Layer)\n- Logical record of committed data mutations.\n- Used for Replication to Replicas & Point-In-Time Recovery (PITR).\n- Row-based (RBR), Statement-based (SBR), or Mixed."]
    end
```

| Dimension | Redo Log | Undo Log | Binary Log (Binlog) |
| :--- | :--- | :--- | :--- |
| **Layer** | InnoDB Storage Engine | InnoDB Storage Engine | MySQL Server (SQL Layer) |
| **Log Type** | Physical-logical page deltas | Logical inverse operations | Logical statement / row state |
| **Scope** | Crash Recovery & Durability | Transaction Rollback & MVCC | Replica Streaming & PITR Backups |
| **Lifecycle** | Circular overwritten files | Reclaimed by Purge Thread | Sequential append-only numbered files |

---

## 3. Internal Two-Phase Commit (2PC): Redo Log & Binlog Synchronization

Because MySQL operates with two separate write logs (InnoDB Redo Log and MySQL Binlog), a server crash between writing the two logs could cause catastrophic divergence:
- If Redo Log commits but Binlog is not written: The Primary keeps the data, but **Replicas never receive it**!
- If Binlog writes but Redo Log rolls back: The Replicas apply a transaction that **does not exist on the Primary**!

MySQL resolves this using an internal **Two-Phase Commit (2PC)**:

```mermaid
sequenceDiagram
    autonumber
    actor Client as Java Spring Boot App
    participant SQL as MySQL Server (SQL Layer)
    participant Binlog as Binary Log (Disk)
    participant InnoDB as InnoDB Storage Engine
    participant Redo as Redo Log (Disk)

    Client->>SQL: COMMIT;
    Note over SQL,InnoDB: Phase 1: Prepare Phase
    SQL->>InnoDB: Prepare Transaction
    InnoDB->>Redo: Write transaction state as PREPARE
    Redo-->>InnoDB: fsync confirmed
    
    Note over SQL,Binlog: Phase 2: Commit Phase
    SQL->>Binlog: Write transaction events & fsync (sync_binlog=1)
    Binlog-->>SQL: Binlog fsync confirmed!
    
    SQL->>InnoDB: Finalize Commit
    InnoDB->>Redo: Write transaction state as COMMITTED
    SQL-->>Client: Transaction Successfully Committed!
```

### Crash Recovery Rules:
1. If the server crashes and a transaction is in `PREPARE` state in the Redo Log:
   - MySQL checks if the corresponding `XID` was flushed to the **Binlog**.
   - If present in Binlog: **Commit** the transaction (replicas received it).
   - If absent in Binlog: **Rollback** the transaction (replicas never saw it).

---

## 4. Durability Tuning: `innodb_flush_log_at_trx_commit`

This parameter controls how frequently the Redo Log buffer is written and flushed (`fsync`) to physical disk:

```mermaid
flowchart TD
    subgraph FlushModes["innodb_flush_log_at_trx_commit Modes"]
        M1["Mode 1 (Default - Full ACID)\nWrite to OS cache + fsync() to DISK on EVERY commit.\nZero data loss guarantee. Maximum disk I/O."]
        M0["Mode 0 (High Throughput / Low Durability)\nLog buffer held in RAM. Flushed & fsynced ONCE per second.\nLoses up to 1 second of transactions on MySQL crash!"]
        M2["Mode 2 (Balanced Compromise)\nWritten to OS Page Cache on every commit, but fsynced ONCE per second.\nSurvives MySQL crash; loses 1 second only on OS power failure."]
    end
```

### Performance Benchmark:
- `Mode 1`: $2,000 \text{ commits/second}$ (limited by disk NVMe IOPS).
- `Mode 2`: $25,000+ \text{ commits/second}$ ($10\times$ throughput improvement).
- **Recommendation**:
  - Keep `Mode 1` for banking, billing, and transactional ledgers.
  - Use `Mode 2` for high-volume telemetry, logging, and non-financial social platforms where losing 1 second of data during a hard power outage is acceptable.

---

## 5. The Doublewrite Buffer: Eliminating Torn Pages

Filesystems typically write data in **4 KB blocks**. InnoDB uses **16 KB pages**.
- When InnoDB flushes a 16 KB page to disk, the operating system executes four separate 4 KB sector writes.
- If the server loses power after writing the second 4 KB block, the 16 KB page is left cut in half: an unrecoverable **Torn Page**!
- Redo logs cannot recover a torn page because redo records contain partial physical deltas that assume a valid original base page.

```mermaid
flowchart TD
    DirtyPage["Dirty 16 KB Buffer Pool Page"] --> DWB["1. Doublewrite Buffer\n(Sequential 2 MB contiguous block on disk)"]
    DWB -->|fsync confirmed| FinalFile[("2. Actual Tablespace (.ibd file)\n(Random I/O to final page address)")]

    subgraph CrashScenario["If Crash Happens During Step 2"]
        CorruptPage["Torn Page in Tablespace (.ibd)"]
        DWB -.->|Crash Recovery restores pristine 16KB image!| CorruptPage
    end
```

### How Doublewrite Works:
1. Before writing a dirty page to its final `.ibd` tablespace location, InnoDB writes the entire 16 KB page to a contiguous disk structure called the **Doublewrite Buffer**.
2. Because it is written contiguously in a single sequential I/O burst, it incurs minimal overhead.
3. If an operating system crash corrupts the page in the main tablespace, InnoDB during startup finds the pristine 16 KB copy in the Doublewrite Buffer, copies it over the torn page, and then applies redo log records normally!

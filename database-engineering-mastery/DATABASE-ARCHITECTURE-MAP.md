# Global Database Architecture Map

This document presents a comprehensive visual architectural map of relational database engine internals, storage topologies, connection lifecycles, and distributed consensus mechanisms.

---

## 🏛️ 1. The Unified Relational Database Engine Architecture

Every modern relational database (PostgreSQL, MySQL InnoDB, Oracle, SQL Server) decomposes into three primary subsystems:
1. **The Transport & Connection Layer:** Manages client network connections, authentication, threads/processes, and query parsing.
2. **The Compute & Optimization Layer:** Rewrites queries, performs cost-based optimization (CBO), and produces an executable physical plan.
3. **The Storage & Buffer Management Layer:** Manages in-memory caching (pages/buffers), durability logging (WAL/Redo), and physical disk serialization.

```mermaid
flowchart TD
    subgraph ClientLayer["Client & Transport Subsystem"]
        ClientApp["Java Spring Boot Application\n(HikariCP Pool)"] -->|TCP Socket Connection| Listener["Network Listener / Connection Manager"]
        Listener --> Auth["Authentication & Session State"]
        Listener --> ThreadHandler["Process / Thread Allocator\n(Postgres: Backend Process per client\nMySQL: Thread per client)"]
    end

    subgraph ComputeLayer["SQL Processing & Optimization Subsystem"]
        ThreadHandler --> Parser["SQL Parser & Lexer\n(Generates Parse Tree)"]
        Parser --> Semantic["Semantic Analyzer & Catalog Resolver\n(Checks tables, columns, permissions)"]
        Semantic --> Rewriter["Query Rewriter / Pre-Processor\n(Expands views, flattens subqueries)"]
        Rewriter --> Optimizer["Cost-Based Query Optimizer (CBO)\n(Evaluates index access, join orders, stats)"]
        Optimizer --> ExecEngine["Execution Engine\n(Executes Volcano Iterator Plan)"]
    end

    subgraph StorageLayer["Storage Engine & Memory Subsystem"]
        ExecEngine <--> BufferPool["Shared Memory / Buffer Pool\n(Postgres: shared_buffers\nMySQL: innodb_buffer_pool)"]
        ExecEngine --> LockManager["Lock Manager & Concurrency Control\n(MVCC, Row Locks, Table Locks, Latches)"]
        
        BufferPool <--> DataFiles["Data Files on Disk (Tables & Indexes)\n(Postgres: 8KB Pages in Heap Files\nMySQL: 16KB Pages in .ibd Tablespaces)"]
        BufferPool --> DirtyPages["Dirty Page Flusher\n(Background Checkpointer & Page Cleaner)"]
        DirtyPages --> DataFiles
        
        ExecEngine --> WALBuffer["Write-Ahead Logging Buffer\n(Postgres: WAL Buffer\nMySQL: Redo Log Buffer)"]
        WALBuffer -->|Synchronous fsync on COMMIT| WALDisk["Durability Log on Disk\n(Postgres: pg_wal/00000001...\nMySQL: ib_logfile0 / redo log)"]
        
        ExecEngine --> MVCCLog["Undo / Version Storage\n(Postgres: Heap Tuples xmin/xmax\nMySQL: Undo Log Segments in ibdata1)"]
    end

    style ClientLayer fill:#e1f5fe,stroke:#0288d1,stroke-width:2px
    style ComputeLayer fill:#fff3e0,stroke:#f57c00,stroke-width:2px
    style StorageLayer fill:#e8f5e9,stroke:#388e3c,stroke-width:2px
```

---

## ⚡ 2. The Write-Ahead Logging (WAL) & Durability Pipeline

Why does a database not write modified rows directly to disk data files on every `INSERT` or `UPDATE`?
- **Random Disk I/O Bottleneck:** Writing a row directly to its physical data block requires random seeks across massive multi-gigabyte files.
- **The WAL Solution:** The engine appends changes sequentially to an append-only commit log (WAL / Redo Log) and writes to in-memory pages. Sequential I/O is orders of magnitude faster than random I/O.

```mermaid
sequenceDiagram
    autonumber
    actor App as Spring Boot (JDBC)
    participant Engine as Database Execution Engine
    participant SharedMem as In-Memory Buffer Pool (8KB/16KB Pages)
    participant WALBuf as In-Memory WAL / Redo Buffer
    participant WALDisk as Disk WAL / Redo Log Files
    participant DataDisk as Disk Table Data Files (Heap / Tablespace)

    App->>Engine: UPDATE accounts SET balance = balance - 100 WHERE id = 42;
    Engine->>SharedMem: 1. Locate Page containing row id=42 (Read from disk if not in cache)
    Engine->>SharedMem: 2. Modify row in memory -> Page is now marked DIRTY
    Engine->>WALBuf: 3. Generate WAL Record describing byte delta
    
    App->>Engine: COMMIT;
    Engine->>WALBuf: 4. Mark transaction committed
    Engine->>WALDisk: 5. fsync WAL Buffer to physical disk sequentially!
    WALDisk-->>Engine: fsync confirmed (DURABILITY GUARANTEED)
    Engine-->>App: COMMIT SUCCESS (Total latency: ~1ms!)

    Note over SharedMem,DataDisk: Asynchronous Background Checkpoint Process (Minutes later)
    SharedMem->>DataDisk: 6. Flush Dirty Pages to Table Files via random write
```

---

## 🌐 3. High Availability & Distributed Topologies

```mermaid
flowchart TD
    subgraph SingleNode["Single Node with Connection Pooler"]
        Client1["Spring Boot App"] --> PgBouncer["PgBouncer / ProxySQL Pooler"]
        PgBouncer --> DB1[("Primary Database (PostgreSQL / MySQL)\nReads & Writes")]
    end

    subgraph PrimaryReplica["Read-Replica High Availability Topology"]
        Client2["Spring Boot App\n(Dynamic DataSource Routing)"] -->|Writes| Primary[("Primary DB (Read/Write)")]
        Client2 -->|Reads| Replica1[("Read Replica 1 (Read Only)")]
        Client2 -->|Reads| Replica2[("Read Replica 2 (Read Only)")]
        Primary -->|Streaming Replication\n(Physical WAL / Binlog)| Replica1
        Primary -->|Streaming Replication\n(Physical WAL / Binlog)| Replica2
    end

    subgraph DistributedSQL["Distributed SQL (Raft / Paxos Consensus)"]
        Client3["Distributed Clients"] --> Node1["Distributed Node 1\n(CockroachDB / YugabyteDB)"]
        Client3 --> Node2["Distributed Node 2"]
        Client3 --> Node3["Distributed Node 3"]
        Node1 <-->|Raft Consensus Range Leases| Node2
        Node2 <-->|Raft Consensus Range Leases| Node3
        Node1 <-->|Raft Consensus Range Leases| Node3
    end
```

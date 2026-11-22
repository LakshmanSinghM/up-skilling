# 01. PostgreSQL Process & Memory Architecture

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Trace the lifecycle of a client connection through the **Postmaster** daemon and dedicated backend processes.
- Deconstruct PostgreSQL's memory hierarchy: **Shared Memory** (`shared_buffers`, WAL buffers) versus **Local Backend Memory** (`work_mem`, `maintenance_work_mem`).
- Explain why PostgreSQL spawns **one OS process per connection** rather than threads, and how this impacts server RAM.
- Size and tune `shared_buffers`, `work_mem`, and connection pools for high-concurrency production deployments.

---

## 2. Process Architecture: The Multi-Process Model

Unlike MySQL or Microsoft SQL Server (which use a single multi-threaded process), PostgreSQL uses a **multi-process architecture** coordinated via Shared Memory:

```mermaid
flowchart TD
    Client["Client Applications\n(Java Spring Boot / HikariCP)"] -->|TCP Socket Connection| Postmaster["Postmaster Main Process\n(Listening on Port 5432)"]
    Postmaster -->|fork() for each connection| BP1["Backend Process 1\n(PID: 1201)"]
    Postmaster -->|fork() for each connection| BP2["Backend Process 2\n(PID: 1202)"]
    Postmaster -->|fork() for each connection| BP3["Backend Process 3\n(PID: 1203)"]

    subgraph Auxiliary["Dedicated Background Auxiliary Processes"]
        CP["Checkpointer\n(Flushes dirty buffers on checkpoint)"]
        BGW["Background Writer (bgwriter)\n(Steadily writes dirty pages to disk)"]
        WALW["WAL Writer\n(Periodically flushes WAL to disk)"]
        AVL["Autovacuum Launcher\n(Spawns autovacuum workers)"]
        AVW["Autovacuum Workers\n(Reclaim dead tuple space)"]
        SC["Stats Collector / PgStat\n(Tracks table/index I/O activity)"]
        ARCH["Archiver\n(Ships WAL segments to S3/cold storage)"]
    end

    BP1 <--> SM[("Shared Memory Segment\nshared_buffers, WAL buffer, Lock table")]
    BP2 <--> SM
    BP3 <--> SM
    Auxiliary <--> SM
```

### The Cost of One-Process-Per-Connection
Each client connection to PostgreSQL forks an independent OS process:
- Each backend process consumes **$5\text{ to }10\text{ MB}$ of baseline RAM** from the OS kernel (page tables, thread state, descriptors).
- If your application opens 1,000 direct connections, PostgreSQL consumes **$10\text{ GB}$ of RAM** just idling!
- Furthermore, context-switching overhead across 1,000 OS processes drastically degrades CPU performance.
- *Production Law*: Never connect hundreds of microservices directly to PostgreSQL. Always front PostgreSQL with a connection pooler like **PgBouncer** running in transaction pooling mode.

---

## 3. Memory Architecture: Shared vs. Local

```mermaid
flowchart TD
    subgraph SharedMem["Shared Memory (Allocated at Server Startup)"]
        SB["shared_buffers\n(Database Cache: 25% of Total System RAM)"]
        WB["wal_buffers\n(Write-Ahead Log cache before disk flush: ~16MB)"]
        CLOG["pg_xact / CLOG\n(Transaction commit status cache)"]
        LT["Lock Table\n(Shared & Exclusive lock tracking)"]
    end

    subgraph LocalMem["Local Process Memory (Allocated per Backend Process on Demand)"]
        WM["work_mem\n(Sorts, Hash Joins, Aggregations)\n*Allocated per query operation, NOT per query!*"]
        MWM["maintenance_work_mem\n(Used by VACUUM, CREATE INDEX, ALTER TABLE)"]
        TB["temp_buffers\n(Holds temporary session tables)"]
    end
```

### A. `shared_buffers`
- The database's primary in-memory cache for table and index 8KB pages.
- **Rule of Thumb**: Set to **$25\%$ of total system RAM** on Linux/Cloud VMs.
  - *Why not 80%?* Unlike other databases, PostgreSQL relies heavily on the **Linux OS Page Cache (Kernel Cache)**. PostgreSQL reads double-buffer through the OS cache, and writes are efficiently handled by kernel dirty page flushing.

### B. The `work_mem` Multiplier Trap
`work_mem` controls how much memory an individual sort (`ORDER BY`), hash table (`Hash Join`), or aggregation (`GROUP BY`) can consume before spilling to disk temporary files.
> [!CAUTION]
> **The Hidden `work_mem` Hazard:**
> `work_mem` is **NOT** allocated once per connection. It is allocated **per operation in a query plan**!
> If a complex query contains 3 Hash Joins and 2 Sort nodes, a single query can allocate:
> $$\text{Memory} = 5 \times \text{work\_mem}$$
> If `work_mem = 64\text{ MB}` and 100 concurrent connections run this query:
> $$\text{Total Allocation} = 100 \times 5 \times 64\text{ MB} = 32\text{ GB RAM!}$$
> If total RAM is exceeded, the Linux Out-Of-Memory (OOM) Killer immediately kills the PostgreSQL primary postmaster process, taking down the entire database!

- **Recommended Production Setting**: Start conservative: `work_mem = 4MB` to `16MB`. For specific analytical batch jobs, increase it only at the session level:
  ```sql
  SET LOCAL work_mem = '256MB';
  -- Run heavy analytical query...
  ```

---

## 4. Key Background Processes & Roles

| Process Name | Responsibility | Critical Failure Mode If Stalled |
| :--- | :--- | :--- |
| **Postmaster** | Listens on port 5432, authenticates clients, forks backend worker processes. | Database is offline; rejects all new TCP connections. |
| **Checkpointer** | Periodically writes all dirty buffer pages to physical disk and writes a checkpoint record to WAL. | Crash recovery time grows from seconds to hours. |
| **Background Writer (`bgwriter`)** | Continuously scans `shared_buffers` using a clock-sweep algorithm to flush dirty pages ahead of time so client backends rarely have to write pages themselves. | Backend client queries stall while forced to write dirty pages to disk themselves. |
| **WAL Writer** | Periodically flushes WAL buffer to physical disk (`wal_writer_delay`). | Increased data loss window during ungraceful server power loss. |
| **Autovacuum Workers** | Scans heap tables to clean dead row versions, updates the Free Space Map (FSM) and Visibility Map (VM), and prevents transaction ID wraparound. | Massive table bloat, disk exhaustion, query slowdowns, and potential database shutdown on XID wraparound. |

---

## 5. Summary & Sizing Formulas for 8GB / 16GB / 64GB Hosts

| System RAM | Recommended `shared_buffers` | Recommended `work_mem` | Recommended `maintenance_work_mem` | Max Safe Direct Connections |
| :--- | :--- | :--- | :--- | :--- |
| **8 GB (Dev/Sandbox)** | 2 GB | 8 MB | 256 MB | 50 (or use PgBouncer) |
| **16 GB (Production Node)** | 4 GB | 16 MB | 512 MB | 100 (or use PgBouncer) |
| **64 GB (Production Node)** | 16 GB | 64 MB | 2 GB | 200 (or use PgBouncer) |

# 02. Connection Pooling Architecture & Resource Tuning

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Disprove the "more connections = faster throughput" fallacy using queueing theory and hardware concurrency limits.
- Size Java Spring Boot **HikariCP** connection pools using Brett Wooldridge's empirical formula.
- Deploy and configure **PgBouncer** in **Transaction Pooling** mode to scale PostgreSQL to 10,000+ client connections.
- Configure **ProxySQL** for MySQL to execute seamless read/write splitting and connection multiplexing.
- Tune Linux operating system kernel parameters (`vm.swappiness`, `vm.dirty_ratio`) for database workloads.

---

## 2. The Connection Fallacy: Why Fewer is Faster

A common beginner mistake is configuring the connection pool to 200 or 500 connections per application instance:
"We have 10 Spring Boot pods, each configured with 100 connections = 1,000 database connections!"

```mermaid
flowchart TD
    subgraph SaturatedDB["1,000 Direct Connections on an 8-Core Host"]
        C["1,000 Competing Backend Threads/Processes"] --> CPU["8 Physical CPU Cores"]
        CPU --> Contention["Massive Context-Switching Overhead (CPU thrashing in Kernel space)"]
        CPU --> LockWait["Lock Mutex Contention (Spinlocks, Row Locks)"]
        CPU --> RAM["Memory Exhaustion (1000 * 10MB = 10 GB overhead)"]
        Contention --> LatencySpike["Throughput Collapses & Latency Spikes to 5,000 ms!"]
    end

    subgraph OptimizedDB["16 Connections on an 8-Core Host"]
        C2["16 Queued Worker Connections"] --> CPU2["8 Physical CPU Cores"]
        CPU2 --> Smooth["Cores execute without context-switching. 100% Cache locality."]
        Smooth --> PeakThroughput["Maximum Hardware TPS & Sub-millisecond Latency!"]
    end
```

### The Empirical Sizing Formula
Brett Wooldridge (author of HikariCP) established the standard pool sizing equation:
$$\text{Pool Size} = (\text{CPU Cores} \times 2) + \text{Effective Spindle / SSD Channel Count}$$

- For a dedicated 8-core database server on an NVMe SSD:
  $$\text{Pool Size} \approx (8 \times 2) + 1 = 17 \text{ connections!}$$
- Surprising Reality: A connection pool of **15 to 25 connections** will outperform and out-scale a pool of 500 connections under heavy concurrency!

---

## 3. HikariCP Production Configuration (Spring Boot 3)

```yaml
# application.yml
spring:
  datasource:
    hikari:
      pool-name: ProductionHikariCP
      maximum-pool-size: 20       # Target maximum physical connections
      minimum-idle: 10            # Keep 10 warm connections ready
      connection-timeout: 30000   # 30 seconds max wait before throwing SQLException
      idle-timeout: 600000        # 10 minutes before idle connection is retired
      max-lifetime: 1800000       # 30 minutes (must be shorter than database wait_timeout)
      auto-commit: true
      leak-detection-threshold: 2000 # Warn if a connection is checked out > 2 seconds!
```

> [!TIP]
> **`leak-detection-threshold = 2000`**: This setting automatically prints a stack trace to your logs if any service method holds a database connection open for longer than 2 seconds (e.g. making an external REST call inside a transaction), catching connection pool starvation bugs immediately!

---

## 4. PostgreSQL Connection Scaling: PgBouncer

Because PostgreSQL forks an OS process per connection, it cannot scale past 300-500 direct connections. **PgBouncer** solves this by acting as a lightweight connection proxy:

```mermaid
flowchart LR
    App1["Spring Boot Pod 1 (50 conns)"] --> PB["PgBouncer Proxy\n(Holds 5,000 idle client sockets in epoll)"]
    App2["Spring Boot Pod 2 (50 conns)"] --> PB
    App3["Spring Boot Pod 3 (50 conns)"] --> PB
    PB -->|"Only 25 Multiplexed Physical Connections!"| PG[("PostgreSQL Server\n(shared_buffers & 8 CPU Cores)")]
```

### The 3 PgBouncer Pooling Modes:
1. **Session Pooling**: A physical connection is leased to the client for the entire life of the TCP socket. (Provides minimal scaling).
2. **Transaction Pooling (Recommended for Microservices)**: A physical connection is leased to the client **only for the duration of a transaction** (`BEGIN ... COMMIT`). When the transaction finishes, the connection is instantly given to another client thread!
   - *Constraint*: Cannot use prepared statements without `server_reset_query`, and cannot use session-level variables (`SET LOCAL` instead of `SET`).
3. **Statement Pooling**: Leased for a single query. Does not support multi-statement transactions.

---

## 5. MySQL Connection Optimization: ProxySQL

**ProxySQL** is a high-performance proxy for MySQL that executes:
1. **Connection Multiplexing**: Thousands of client frontend connections multiplexed across tens of backend connections.
2. **Automated Read/Write Splitting**: Queries matching `^SELECT.*FOR UPDATE` or mutations go to Hostgroup 0 (Primary); read-only `SELECT` queries go to Hostgroup 1 (Read Replicas).
3. **Query Result Caching**: In-memory caching for repetitive lookup queries directly at the proxy layer.

---

## 6. Linux Operating System Kernel Tuning for Databases

Relational database engines must be accompanied by proper Linux kernel configuration (`/etc/sysctl.conf`):

```ini
# 1. Minimize Linux Swapping (Never swap database RAM to disk!)
vm.swappiness = 1

# 2. Prevent sudden I/O pauses from massive dirty page flushes
# Flush dirty kernel pages continuously in background when dirty memory reaches 5%
vm.dirty_background_ratio = 5
# Block applications from writing more dirty pages if dirty memory reaches 10%
vm.dirty_ratio = 10

# 3. Increase max network socket queue length
net.core.somaxconn = 4096

# 4. Disable Transparent Huge Pages (THP) for PostgreSQL / MySQL
# THP causes memory fragmentation and severe latency spikes in databases!
echo never > /sys/kernel/mm/transparent_hugepage/enabled
echo never > /sys/kernel/mm/transparent_hugepage/defrag
```

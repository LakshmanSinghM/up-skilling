# 01. Vertical vs. Horizontal Scaling & Core Performance Metrics

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Contrast the physical and financial limits of **Vertical Scaling (Scale-Up)** versus the operational complexity of **Horizontal Scaling (Scale-Out)**.
- Differentiate between **Read Scaling** (Replication, Caching) and **Write Scaling** (Partitioning, Sharding).
- Define and measure the primary operational metrics: **QPS**, **TPS**, **Latency Percentiles ($p50, p95, p99, p99.9$)**, and **IOPS**.
- Explain the tail latency amplification problem in microservice architectures.

---

## 2. Vertical vs. Horizontal Scaling

```mermaid
flowchart TD
    subgraph Vertical["Vertical Scaling (Scale-Up)"]
        V1["Single Large Server\n(e.g. AWS r6i.32xlarge: 128 vCPUs, 1,024 GB RAM)"]
        V1 --> V_Pros["Pros: Simple single-node ACID, zero distributed joins, no sharding logic."]
        V1 --> V_Cons["Cons: Exponential cost curve, hardware ceiling, single point of failure (SPOF)."]
    end

    subgraph Horizontal["Horizontal Scaling (Scale-Out)"]
        H1["Cluster of 10 Smaller Nodes\n(e.g. 10x 16-core nodes)"]
        H1 --> H_Pros["Pros: Linear scaling, independent fault domains, cost-effective commodity VMs."]
        H1 --> H_Cons["Cons: Distributed transactions, network partitions, cross-shard joins, schema migrations."]
    end
```

### The Scaling Strategy Spectrum:
1. **Optimize Single Node First**: Proper indexes, query tuning, connection pooling (HikariCP / PgBouncer).
2. **Read Scaling**: Add read-only replicas using asynchronous physical replication.
3. **Caching**: Offload repetitive reads to an in-memory Redis cluster.
4. **Data Lifecycle Partitioning**: Move cold historical data to separate tables/storage via Range Partitioning.
5. **Horizontal Write Sharding**: Shard database across nodes by tenant or customer ID (Vitess, Citus, CockroachDB).

---

## 3. Core Database Performance Metrics

```mermaid
flowchart LR
    QPS["QPS (Queries Per Second)\nTotal individual SQL statements executed per second."]
    TPS["TPS (Transactions Per Second)\nTotal atomic transactions (BEGIN..COMMIT) completed per second."]
    Latency["Latency Percentiles (p50, p95, p99, p99.9)\nTime taken for query to complete at given percentile."]
    IOPS["Disk IOPS & Bandwidth\nInput/Output operations per second on physical NVMe/EBS storage."]
```

### Why Mean Latency is a Dangerous Lie: The Tail Latency Problem
Never monitor "Average Latency" in production. If average latency is 5ms:
- $95\%$ of queries may take 2ms.
- But the $99.9\text{th}$ percentile ($p99.9$) might take **4,500ms**!
- If a single frontend page executes 50 database calls across 10 microservices, the probability that a user experiences the $p99$ tail latency is:
  $$P(\text{User hits slow query}) = 1 - (1 - 0.01)^{50} \approx 39.5\%!$$
- More than **1 out of 3 users** will suffer extreme lag even though "average latency" appears healthy.

---

## 4. Hardware Saturation Models
- **CPU Saturation**: If CPU utilization exceeds $70\%$, queuing delays grow exponentially (M/M/1 queuing theory).
- **Disk I/O Saturation**: When disk read queues (`avgqu-sz`) spike, queries wait on `DataFileRead` latches, stalling connection pools.
- **Network Saturation**: Moving large result sets (`SELECT *`) saturates the 10Gbps/25Gbps VPC network interface.

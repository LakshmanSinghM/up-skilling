# 01. Database System Design & Capacity Planning Framework

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Apply a structured 5-step framework to navigate database architecture interviews.
- Formulate mathematical estimations for **Read/Write QPS**, **Peak TPS**, **5-Year Storage Capacity**, **IOPS Budgets**, and **RAM Working Sets**.
- Factor in index bloat, MVCC tuple overhead, and replication multipliers.
- Translate business requirements into concrete database infrastructure sizing.

---

## 2. The 5-Step Database System Design Framework

```mermaid
flowchart TD
    Step1["Step 1: Understand Access Patterns & SLA Requirements\n- Read-heavy (10:1) vs. Write-heavy (1:1)?\n- P99 Latency SLA (< 10ms)?\n- Consistency: Strict Linearizability vs. Eventual Consistency?"]
    Step2["Step 2: Mathematical Capacity & Resource Sizing\n- DAU -> Average QPS -> Peak QPS\n- Storage (1-year & 5-year with index/WAL overhead)\n- RAM Working Set (80/20 Pareto rule)\n- Disk IOPS & Throughput"]
    Step3["Step 3: Relational Schema & Indexing Design\n- Primary keys, foreign key constraints, data types\n- Composite & Covering indexes aligned with Top queries"]
    Step4["Step 4: Scalability & High Availability Architecture\n- Primary-Replica read scaling\n- Partitioning (Range, Hash) & Sharding key selection\n- Caching tier (Redis) & Connection pooling (PgBouncer)"]
    Step5["Step 5: Failure Modes, Bottlenecks & Observability\n- Failover, split-brain, replication lag, slow queries"]

    Step1 --> Step2 --> Step3 --> Step4 --> Step5
```

---

## 3. Mathematical Capacity Estimation Formulas

### A. Throughput (QPS / TPS)
Given: **50 Million Daily Active Users (DAU)**. Each user executes an average of **20 reads** and **2 writes** per day:

$$\text{Total Daily Reads} = 50,000,000 \times 20 = 1,000,000,000 \text{ reads/day}$$
$$\text{Total Daily Writes} = 50,000,000 \times 2 = 100,000,000 \text{ writes/day}$$

Seconds per day $\approx 86,400 \approx 100,000$ for napkin math:
$$\text{Average Read QPS} = \frac{1,000,000,000}{100,000} \approx 10,000 \text{ reads/sec}$$
$$\text{Average Write TPS} = \frac{100,000,000}{100,000} \approx 1,000 \text{ writes/sec}$$

**Peak Multiplier**: Traffic is never evenly distributed. Apply a $2\times \text{ to } 3\times$ peak traffic multiplier:
$$\text{Peak Read QPS} = 10,000 \times 2.5 = 25,000 \text{ QPS}$$
$$\text{Peak Write TPS} = 1,000 \times 2.5 = 2,500 \text{ TPS}$$

---

### B. Storage Sizing & The $2\times$ Overhead Rule
Suppose each write creates an `order` record:
- Row size: 500 bytes.
- Daily Raw Data: $100,000,000 \times 500 \text{ bytes} = 50\text{ GB/day}$.
- 1-Year Raw Data: $50\text{ GB} \times 365 \approx 18.25\text{ TB/year}$.
- 5-Year Raw Data: $18.25\text{ TB} \times 5 \approx 91.25\text{ TB}$.

> [!CRITICAL]
> **The Real-World Storage Multiplier**:
> Raw payload size is **never** equal to physical disk consumption!
> 1. **Indexes**: Secondary indexes consume $50\%$ to $100\%$ of table size.
> 2. **Page Fragmentation & MVCC Overhead**: Slotted page free space, dead tuples, TOAST.
> 3. **WAL / Binlog retention**: Local log retention before archival.
> **Rule of Thumb**: Multiply raw payload storage by **$2.0\times$**:
> $$\text{Total 5-Year Storage} = 91.25\text{ TB} \times 2.0 \approx 182.5\text{ TB}$$
> With 3-node replication factor (1 Primary + 2 Replicas):
> $$\text{Total Cluster Storage} = 182.5\text{ TB} \times 3 \approx 547.5\text{ TB}$$

---

### C. RAM Working Set (The 80/20 Pareto Rule)
A database performs sub-millisecond reads only if the "hot data" fits in RAM (Buffer Pool).
- According to the Pareto Principle, **$20\%$ of the data generates $80\%$ of the read traffic**:
  $$\text{1-Year Hot Working Set} = 18.25\text{ TB} \times 20\% \approx 3.65\text{ TB of RAM}$$
- If single-host RAM is limited to 512 GB, the data **must be sharded** horizontally across $\lceil 3.65\text{ TB} / 384\text{ GB} \rceil \approx 10$ database shards!

---

### D. IOPS Requirements
- Peak Writes: 2,500 TPS.
- Each write touches: Table page + 3 Secondary indexes + WAL/Redo log = $\approx 5$ page writes.
- Write IOPS required: $2,500 \times 5 = 12,500 \text{ Write IOPS}$.
- Cloud Provisioning: AWS gp3 provides 3,000 baseline IOPS. To sustain 12,500 IOPS, you must provision dedicated `io2` EBS volumes or configure a stripped RAID-0 NVMe SSD array.

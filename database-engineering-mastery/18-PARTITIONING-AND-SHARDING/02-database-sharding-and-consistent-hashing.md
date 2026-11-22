# 02. Database Sharding Architectures & Consistent Hashing

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain when a database must transition from single-node partitioning to **Horizontal Database Sharding**.
- Select optimal **Shard Keys** to minimize cross-shard transactions and eliminate hot spots.
- Deconstruct the mathematics of **Consistent Hashing** and virtual nodes (vnodes).
- Contrast **Single-Shard Directed Queries** with **Scatter-Gather Parallel Queries**.

---

## 2. When to Shard: The Three Sharding Triggers

Native partitioning scales a table within a single server. You must shard across multiple database servers when:
1. **Write IOPS & TPS Ceiling**: The primary database has reached maximum hardware CPU/NVMe write limits ($> 15,000 \text{ writes/sec}$).
2. **Buffer Pool Eviction**: The active working set exceeds the maximum RAM capacity of physical server hardware ($> 1\text{ TB}$).
3. **Blast Radius Reduction**: An outage on one customer's shard must not bring down the entire SaaS enterprise.

---

## 3. Shard Key Selection & Hot Shards

The shard key dictates how rows are partitioned across physical database instances:

```mermaid
flowchart TD
    Router["Shard Router / Proxy\n(e.g. Citus / Vitess / Spring Boot Router)"]
    
    Router -->|hash(user_id) % 3 == 0| Shard1[("Database Shard 1\n(user_id 0..10M)")]
    Router -->|hash(user_id) % 3 == 1| Shard2[("Database Shard 2\n(user_id 10M..20M)")]
    Router -->|hash(user_id) % 3 == 2| Shard3[("Database Shard 3\n(user_id 20M..30M)")]
```

### The Three Sharding Strategies:
1. **Hash-Based Sharding**: Computes `hash(shard_key)`. Guarantees even data distribution.
   - *Downside*: Range queries (`WHERE created_at BETWEEN ? AND ?`) must be executed across **all shards simultaneously** (Scatter-Gather).
2. **Range-Based Sharding**: Routes based on ID ranges (`1..1,000,000` to Shard 1).
   - *Downside*: The newest shard takes 100% of write traffic while older shards sit idle (**Hot Shard Problem**).
3. **Entity/Tenant-Based Sharding**: All data for a single corporate customer (`tenant_id = 42`) resides entirely within Shard 1.
   - *Benefit*: All relational joins (`orders JOIN order_items JOIN customers`) run locally with full ACID integrity!
   - *Risk*: A massive enterprise customer (e.g. Walmart) outgrows a single shard (**The Celebrity Shard Problem**).

---

## 4. Consistent Hashing & Virtual Nodes (vnodes)

In basic modulo hashing:
$$\text{Target Shard} = \text{hash}(\text{key}) \pmod N$$
If you have 4 shards and add a 5th shard ($N = 4 \rightarrow 5$), almost **$80\%$ of all existing data keys** must be physically migrated between servers!

### The Consistent Hash Ring
Consistent hashing maps both **Nodes** and **Keys** onto a circular $2^{32}-1$ integer ring:

```mermaid
flowchart TD
    subgraph HashRing["Consistent Hash Ring (0 to 2^32 - 1)"]
        N1["Node A (Token: 1000)"]
        K1["Key 'user_42' (Hash: 2500)"]
        N2["Node B (Token: 5000)"]
        K2["Key 'user_99' (Hash: 7000)"]
        N3["Node C (Token: 9000)"]
    end

    K1 -->|Walk clockwise| N2
    K2 -->|Walk clockwise| N3
```

- A key is assigned to the **first node encountered walking clockwise** along the ring.
- When a new Node D is added: only the keys between its predecessor and its position move to Node D. **Only $1/N$ of keys are relocated**!

### Virtual Nodes (vnodes)
To prevent uneven cluster distribution (where one node owns $60\%$ of the ring), each physical database server is assigned **100 to 256 virtual tokens (vnodes)** distributed randomly across the ring. This balances data uniformly across heterogeneous hardware.

---

## 5. Single-Shard Query vs. Scatter-Gather Query

| Query Type | SQL Example | Execution Pattern | Latency SLA |
| :--- | :--- | :--- | :--- |
| **Directed Single-Shard** | `SELECT * FROM orders WHERE customer_id = 42;` | Shard router hashes `customer_id=42` and targets Shard 3 directly. Zero cross-shard communication. | **$< 2\text{ ms}$** |
| **Scatter-Gather Multi-Shard**| `SELECT * FROM orders WHERE status = 'PENDING' ORDER BY order_date DESC LIMIT 10;` | Router broadcasts query to **all 16 shards in parallel**, collects 10 rows from each shard (160 rows), and merges/sorts them in memory. | **$50\text{ ms} - 250\text{ ms}$** (Tied to slowest shard!) |

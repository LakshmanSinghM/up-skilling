# Module 18: Partitioning & Sharding — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Partition Pruning Verification
Given a table partitioned by month on `order_date`:
```sql
SELECT customer_id, SUM(total_amount) 
FROM orders 
WHERE order_date >= '2026-02-01' AND order_date <= '2026-02-28' 
GROUP BY customer_id;
```
1. Write the `EXPLAIN` query in PostgreSQL to verify that only `orders_2026_02` is scanned.
2. What PostgreSQL parameter controls partition pruning at query planning and execution time?

#### Solution:
1. `EXPLAIN (ANALYZE, COSTS OFF) SELECT ...`
The output will list only `Seq Scan on orders_2026_02` (or `Bitmap Heap Scan`), completely omitting partitions from January, March, April, etc.
2. **`enable_partition_pruning = on`** (enabled by default in PostgreSQL 11+).

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why must the partition key column be included in the Primary Key of a partitioned table in PostgreSQL and MySQL?
**Answer:**
Relational databases enforce primary key uniqueness using an index (a B+Tree). In a partitioned table, each partition is an independent physical table with its own independent B+Tree index.
If the partition key were not part of the primary key, then inserting a new row with ID `42` into partition `orders_2026` would require the database engine to search the B+Trees of **every single partition across disk** (2024, 2025, 2026, 2027) to verify that ID `42` does not already exist elsewhere. This would degrade `INSERT` performance into a multi-table cross-disk sequential search. By forcing the partition key into the primary key, the engine knows that uniqueness is strictly local to the single partition target!

---

### Q2: What is the "Celebrity Shard Problem" and how do you mitigate it in multi-tenant SaaS architectures?
**Answer:**
The Celebrity Shard Problem (or Hot Shard Problem) occurs in tenant-based sharding when a single massive customer (e.g. an enterprise tenant with 10 million transactions) shares a shard with smaller tenants, or when a celebrity user (e.g. 50 million followers) causes extreme write/read concentration on a single shard.
- **Mitigation Strategies**:
  1. **Dedicated Tenant Sharding**: Large enterprise tenants are detected and migrated onto dedicated, isolated database instances ("VIP Shards").
  2. **Compound Sharding Keys**: Instead of sharding by `tenant_id` alone, shard by `(tenant_id, hash(user_id))` or `(tenant_id, date_trunc('month', created_at))`, distributing the celebrity tenant's data across multiple shards while keeping smaller tenants unified.
  3. **Aggressive Read Caching**: Terminate high-frequency read spikes for celebrity profiles in a Redis caching tier before reaching database storage.

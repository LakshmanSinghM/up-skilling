# Module 18: Partitioning & Sharding

Welcome to **Module 18: Partitioning & Sharding**. This module explores scaling single-instance and distributed datasets using horizontal/vertical partitioning and application-level sharding.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Native Partitioning:** Declarative partitioning in PostgreSQL and MySQL (Range, List, Hash, Composite), partition pruning.
2. **Database Sharding:** When native partitioning is insufficient, shard keys, shard routing, range vs. hash sharding.
3. **Consistent Hashing:** Ring topology, virtual nodes, minimizing key rebalancing during shard scaling.
4. **Sharding Pitfalls:** Cross-shard joins, cross-shard transactions, hot shards, global auto-incrementing IDs (Snowflake ID generation).
5. **Hands-On Implementations:** 500-million-row partitioned orders table, 16-shard customer database simulation.

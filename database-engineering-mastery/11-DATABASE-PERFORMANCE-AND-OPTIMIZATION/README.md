# Module 11: Database Performance & Query Optimization

Welcome to **Module 11: Database Performance & Optimization**. This module teaches how to diagnose, profile, tune, and optimize database systems under heavy production load.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Query Diagnostics:** Enabling slow query logs, `pg_stat_statements`, MySQL Performance Schema, identifying top CPU and I/O consuming queries.
2. **Query Plan Optimization:** Diagnosing bad execution plans, index hints, eliminating sequential scans, forcing join strategies.
3. **Indexing Tuning:** Removing redundant indexes, index bloat remediation, partial indexes, covering indexes.
4. **Buffer & Memory Tuning:** Sizing `shared_buffers` / `innodb_buffer_pool_size`, `work_mem`, checkpoint frequency.
5. **Connection Optimization:** Connection pooling with HikariCP, PgBouncer, and ProxySQL.
6. **Hardware & I/O Bottlenecks:** Disk IOPS, sequential vs. random I/O, NVMe caching, memory saturation.

# Module 08: PostgreSQL Internals Deep Dive

Welcome to **Module 08: PostgreSQL Internals Deep Dive**. This module deconstructs the low-level operating mechanics of PostgreSQL 16+.

---

## 📑 Planned Syllabus & Learning Sequence
1. **PostgreSQL Process Architecture:** Postmaster, backend worker processes, checkpointer, background writer, WAL writer, autovacuum launcher.
2. **Shared Memory Architecture:** `shared_buffers`, WAL buffers, CLOG (commit log), lock tables, `work_mem`, `maintenance_work_mem`.
3. **Storage Subsystem:** 8KB heap pages, slotted page layout, tuple headers (`xmin`, `xmax`, `ctid`, infomask), TOAST (The Oversized-Attribute Storage Technique).
4. **PostgreSQL MVCC & VACUUM:** Dead tuple generation, table bloat, index bloat, standard `VACUUM` vs. `VACUUM FULL`, tuning `autovacuum`.
5. **Durability & WAL:** WAL records, checkpoints, full page writes (FPW), crash recovery pipeline.
6. **Advanced PostgreSQL Features:** Native JSONB with GIN indexing, Arrays, PostGIS, Extensions, Declarative Partitioning.

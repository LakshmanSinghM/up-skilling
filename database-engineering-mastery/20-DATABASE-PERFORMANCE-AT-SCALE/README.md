# Module 20: Database Performance at Scale

Welcome to **Module 20: Database Performance at Scale**. This module covers operational optimizations required to support millions of queries per second across large database clusters.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Connection Multiplexing:** PgBouncer (Session, Transaction, Statement pooling), ProxySQL (Query rules, read/write splitting).
2. **Lock Contention & Hot Rows:** Counter updates, inventory reservations, optimistic locking retries, row lock mitigation.
3. **Pagination at Scale:** Why `OFFSET` degrades $\mathcal{O}(N)$, Keyset cursor pagination ($\mathcal{O}(1)$), deferred joins.
4. **Bulk Ingestion:** PostgreSQL `COPY`, MySQL `LOAD DATA INFILE`, batch inserts, unlogged tables.
5. **Maintenance & Bloat:** Continuous autovacuum tuning, index reindexing (`REINDEX CONCURRENTLY`), table defragmentation.

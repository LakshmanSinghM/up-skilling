# Module 06: Indexing & Query Execution Engine

Welcome to **Module 06: Indexing & Query Execution Engine**. This module explores the internal anatomy of database indexes, B+Tree mechanics, query planning, cost-based optimizers, and `EXPLAIN ANALYZE` profiling.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Why Indexes Exist:** The physics of random vs. sequential disk reads, table scans ($\mathcal{O}(N)$) vs. index seeks ($\mathcal{O}(\log N)$).
2. **Index Data Structures:** B+Tree internals, Hash indexes, GIN, GiST, BRIN (Postgres).
3. **Index Types:** Clustered vs. Secondary indexes, Composite indexes (Leftmost prefix rule), Covering indexes (`INCLUDE`), Partial/Filtered indexes, Functional/Expression indexes.
4. **Index Selectivity & Cardinality:** How database statistics determine whether the optimizer uses an index scan or falls back to a sequential scan.
5. **Query Planner & Optimizer:** Cost-Based Optimizer (CBO), access methods (Index Scan, Index-Only Scan, Bitmap Index Scan, Seq Scan).
6. **Profiling with `EXPLAIN ANALYZE`:** Reading execution trees, identifying cost, actual time, loops, rows filtered, and buffer hits.

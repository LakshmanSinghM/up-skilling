# Module 05: Normalization & Data Modeling

Welcome to **Module 05: Normalization & Data Modeling**. This module covers relational data modeling, database anomalies, normal forms (1NF through 5NF, BCNF), functional dependencies, and when to intentionally denormalize in high-traffic applications.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Database Anomalies:** Insertion, Update, and Deletion anomalies in unnormalized designs.
2. **Functional Dependencies:** Trivial, Non-trivial, Partial, and Transitive dependencies.
3. **Normal Forms Deep Dive:**
   - 1NF (Atomicity, no repeating groups)
   - 2NF (Elimination of partial key dependencies)
   - 3NF (Elimination of transitive dependencies)
   - BCNF (Boyce-Codd Normal Form)
   - 4NF (Multi-valued dependencies) & 5NF (Join dependencies)
4. **Pragmatic Denormalization:** When and how to denormalize in read-heavy and high-throughput systems without data corruption.
5. **Schema Evolution:** Zero-downtime schema migrations with Flyway/Liquibase.

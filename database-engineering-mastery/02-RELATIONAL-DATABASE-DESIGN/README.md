# Module 02: Relational Database Design & Relationships

Welcome to **Module 02: Relational Database Design**. This high-priority module deconstructs keys, referential integrity, and all cardinalities of relationships (1:1, 1:N, M:N, self-referencing, cascading).

---

## 📑 Planned Syllabus & Learning Sequence
1. **Keys & Identity:** Primary keys, Natural vs. Surrogate keys, Composite keys, Candidate keys, UUIDs.
2. **Integrity & Constraints:** Referential integrity, Unique constraints, Check constraints, Foreign key cascades (`ON DELETE CASCADE`, `SET NULL`, `RESTRICT`).
3. **Cardinality & Relationships:**
   - One-to-One (`User -> Profile`)
   - One-to-Many / Many-to-One (`Department -> Employees`, `Order -> Order Items`, `Customer -> Addresses`)
   - Many-to-Many (`Student -> Courses`, `Product -> Categories`) with Junction Tables & Associative Entities
   - Self-Referencing & Hierarchical (`Employee -> Manager`)
4. **Spring Data JPA & Hibernate Mapping:** `@OneToMany`, `@ManyToOne`, `@ManyToMany`, orphan removal, cascading, and generated SQL analysis.
5. **Exercises & Production Scenarios:** Comprehensive hands-on labs and 20 interview Q&A.

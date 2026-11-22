# Module 05: Normalization Exercises, Labs & Interview Masterclass

Welcome to the assessment and interview masterclass for **Module 05: Normalization & Data Modeling**.

---

## 🎯 SECTION 1: Hands-on Schema Decomposition Labs

### Lab 5.1: Hospital Patient Care Decomposition Lab
Given an unnormalized spreadsheet:
`patient_ssn, patient_name, doctor_id, doctor_name, hospital_room, bed_no, medication_name, dosage`
- Identify all functional dependencies.
- Decompose the schema step-by-step into 1NF, 2NF, and 3NF.
- Identify candidate keys and foreign keys.

---

## 💡 SECTION 2: Complete Solutions to Labs

### Solution 5.1: Step-by-Step 3NF Decomposition
1. **Functional Dependencies:**
   - `patient_ssn -> patient_name`
   - `doctor_id -> doctor_name`
   - `{patient_ssn, doctor_id, medication_name} -> dosage, hospital_room, bed_no`
2. **Decomposed 3NF Relations:**
   - `patients (patient_ssn PK, patient_name)`
   - `doctors (doctor_id PK, doctor_name)`
   - `admissions (admission_id PK, patient_ssn FK, doctor_id FK, hospital_room, bed_no)`
   - `prescriptions (admission_id FK, medication_name, dosage, PRIMARY KEY (admission_id, medication_name))`

---

## 💼 SECTION 3: 20 Senior & Architect Interview Questions

### Q01: What is the core difference between 2NF and 3NF?
**Answer:** 2NF addresses **partial dependencies**: in a table with a composite primary key, every non-key attribute must depend on the entire composite key, not a subset. 3NF addresses **transitive dependencies**: non-key attributes cannot depend on other non-key attributes ($X \rightarrow Y \rightarrow Z$).

### Q02: What is Boyce-Codd Normal Form (BCNF) and when is 3NF not enough?
**Answer:** BCNF is a stricter version of 3NF. A relation is in BCNF if and only if **for every functional dependency $X \rightarrow Y$, $X$ is a superkey (candidate key)**. 3NF allows $X$ to not be a candidate key if $Y$ is a prime attribute (part of a candidate key). BCNF eliminates this loophole in tables with overlapping composite candidate keys.

### Q03: When is intentional denormalization justified in a high-traffic production system?
**Answer:** When multi-table relational joins cause measurable CPU bottlenecks and latency spikes on high-throughput read paths, or when business integrity requires **historical snapshotting** (such as freezing product prices and tax rates on past order receipts so that catalog updates do not alter historical accounting records).

### Q04: How do you prevent data drift when denormalizing aggregate counters like `item_count`?
**Answer:** By updating the counter atomically within the exact same database transaction that inserts or deletes the child item (via atomic SQL `UPDATE orders SET item_count = item_count + 1 WHERE id = ?`), or by driving counter updates via an event-driven Change Data Capture (CDC) stream with idempotent consumer deduplication.

### Q05: What is the difference between a Star Schema and a Snowflake Schema in data modeling?
**Answer:** Both are dimensional modeling schemas used in analytical data warehouses (OLAP). In a **Star Schema**, a central fact table references flat, completely denormalized dimension tables, optimizing read query performance by minimizing joins. In a **Snowflake Schema**, dimension tables are normalized into hierarchies (e.g., product references sub-category, which references category), saving storage space at the cost of requiring more joins during analytical queries.

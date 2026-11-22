# Module 07: Transactions, ACID & Concurrency Control

Welcome to **Module 07: Transactions & Concurrency Control**. This module explores ACID guarantees, ANSI isolation levels, concurrency anomalies, Multi-Version Concurrency Control (MVCC), and locking mechanics.

---

## 📑 Planned Syllabus & Learning Sequence
1. **ACID Guarantees:** Atomicity, Consistency, Isolation, Durability.
2. **Transaction Control:** `BEGIN`, `COMMIT`, `ROLLBACK`, `SAVEPOINT`.
3. **Concurrency Anomalies:** Dirty Reads, Non-Repeatable Reads, Phantom Reads, Lost Updates, Write Skew.
4. **ANSI Isolation Levels:** `READ UNCOMMITTED`, `READ COMMITTED`, `REPEATABLE READ`, `SERIALIZABLE`.
5. **MVCC (Multi-Version Concurrency Control):** How readers do not block writers and writers do not block readers.
6. **Locking Mechanics:** Row locks, Table locks, Intent locks, Gap locks, Next-Key locks, Lock escalation.
7. **Deadlocks:** Detection, prevention, lock timeouts, graph cycle analysis.
8. **Optimistic vs. Pessimistic Locking:** Implementation in Spring Data JPA (`@Version` vs. `PESSIMISTIC_WRITE`).

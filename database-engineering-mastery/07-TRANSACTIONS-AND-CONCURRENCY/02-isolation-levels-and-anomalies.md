# 02. Transaction Isolation Levels & Concurrency Anomalies

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Identify and reproduce the five major concurrency anomalies: **Dirty Read**, **Non-Repeatable Read**, **Phantom Read**, **Lost Update**, and **Write Skew**.
- Compare the four ANSI SQL-92 isolation levels: `READ UNCOMMITTED`, `READ COMMITTED`, `REPEATABLE READ`, and `SERIALIZABLE`.
- Understand the architectural divergence between **PostgreSQL's Serializable Snapshot Isolation (SSI)** and **MySQL InnoDB's Next-Key Locking**.
- Select the minimal sufficient isolation level for financial ledgers, inventory booking, and real-time gaming state.

---

## 2. The 5 Concurrency Anomalies Explained

```mermaid
flowchart TD
    subgraph Anomalies["The 5 Concurrency Anomalies"]
        A1["1. Dirty Read\nTx1 reads changes made by Tx2 before Tx2 commits. Tx2 then rolls back!"]
        A2["2. Non-Repeatable Read (Fuzzy Read)\nTx1 reads row X. Tx2 updates row X and commits. Tx1 re-reads row X and sees different values!"]
        A3["3. Phantom Read\nTx1 runs range query (WHERE balance > 1000) -> returns 5 rows.\nTx2 inserts a 6th row and commits.\nTx1 re-runs same query -> returns 6 rows!"]
        A4["4. Lost Update\nTx1 & Tx2 read balance=100 concurrently.\nTx1 adds 50 -> writes 150.\nTx2 adds 20 -> writes 120, completely overwriting Tx1's 50!"]
        A5["5. Write Skew\nTx1 & Tx2 read overlapping state, verify an invariant,\nand modify disjoint data, breaking the invariant together!"]
    end
```

### Detailed Breakdown of Write Skew (The Classic Hospital On-Call Problem)
- **Constraint**: At least one doctor must always remain on call.
- Currently, Dr. Alice and Dr. Bob are both on call.
- **Transaction 1 (Alice requests off)**:
  - Query: `SELECT COUNT(*) FROM on_call;` $\rightarrow$ Result: 2.
  - Check: $2 > 1$, so Alice can leave.
  - Action: `UPDATE on_call SET active = FALSE WHERE doctor = 'Alice';`
- **Transaction 2 (Bob requests off concurrently)**:
  - Query: `SELECT COUNT(*) FROM on_call;` $\rightarrow$ Result: 2.
  - Check: $2 > 1$, so Bob can leave.
  - Action: `UPDATE on_call SET active = FALSE WHERE doctor = 'Bob';`
- **Both Transactions Commit**:
  - Neither Alice nor Bob modified the other's row (no row lock collision).
  - But now **zero doctors are on call**! The business invariant is violated.
  - *Resolution*: Only `SERIALIZABLE` isolation or explicit pessimistic row locking (`SELECT FOR UPDATE`) prevents Write Skew.

---

## 3. ANSI SQL-92 Isolation Levels Matrix

| Isolation Level | Dirty Read | Non-Repeatable Read | Phantom Read | Write Skew |
| :--- | :---: | :---: | :---: | :---: |
| **READ UNCOMMITTED** | Allowed | Allowed | Allowed | Allowed |
| **READ COMMITTED** | **Prevented** | Allowed | Allowed | Allowed |
| **REPEATABLE READ** | **Prevented** | **Prevented** | **Prevented\*** | Allowed |
| **SERIALIZABLE** | **Prevented** | **Prevented** | **Prevented** | **Prevented** |

> [!IMPORTANT]
> **The PostgreSQL vs. MySQL Difference at `REPEATABLE READ`:**
> - In **MySQL InnoDB**, `REPEATABLE READ` is the **default**. It uses **Next-Key Locking** (Record Locks + Gap Locks) to prevent Phantom Reads on write operations!
> - In **PostgreSQL**, `READ COMMITTED` is the **default**. PostgreSQL's `REPEATABLE READ` creates a single MVCC snapshot at the start of the transaction, which also prevents Phantom Reads during `SELECT`. However, PostgreSQL detects concurrent updates to the same row at this level and aborts with: `ERROR: could not serialize access due to concurrent update`.
> - In PostgreSQL, `READ UNCOMMITTED` behaves identically to `READ COMMITTED` (PostgreSQL does not allow dirty reads under any circumstance).

---

## 4. Demonstrating Anomalies with Raw SQL

### Reproducing Dirty Read (MySQL only; PostgreSQL rejects dirty reads)
```sql
-- Session 1:
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
START TRANSACTION;
UPDATE accounts SET balance = balance - 1000 WHERE id = 1; -- (Uncommitted!)

-- Session 2:
SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
START TRANSACTION;
SELECT balance FROM accounts WHERE id = 1; -- Reads modified balance!

-- Session 1:
ROLLBACK; -- Session 2 just acted on imaginary money!
```

### Reproducing Lost Update
```sql
-- Session 1 & Session 2 (Both at READ COMMITTED)
-- Time 1: Session 1 reads balance
SELECT balance FROM accounts WHERE id = 1; -- returns 500

-- Time 2: Session 2 reads balance
SELECT balance FROM accounts WHERE id = 1; -- returns 500

-- Time 3: Session 1 calculates (500 + 100 = 600)
UPDATE accounts SET balance = 600 WHERE id = 1;
COMMIT;

-- Time 4: Session 2 calculates (500 + 50 = 550)
UPDATE accounts SET balance = 550 WHERE id = 1; -- Overwrites Session 1's 600!
COMMIT;
-- Result: Balance is 550. The $100 added by Session 1 is permanently lost!
```

### Eliminating Lost Update: Atomic Arithmetic or Pessimistic Lock
```sql
-- Solution A: Atomic In-Place Update (Engine locks row during execution)
UPDATE accounts SET balance = balance + 50 WHERE id = 1;

-- Solution B: Explicit Pessimistic Row Lock
BEGIN;
SELECT balance FROM accounts WHERE id = 1 FOR UPDATE;
-- Session 2 is blocked until Session 1 completes COMMIT or ROLLBACK!
UPDATE accounts SET balance = 550 WHERE id = 1;
COMMIT;
```

---

## 5. Summary & Engineering Recommendations
1. Keep the database default (`READ COMMITTED` in Postgres, `REPEATABLE READ` in MySQL) for $95\%$ of queries.
2. For high-contention financial balance mutations, use **atomic SQL updates** (`balance = balance - ?`) or **Optimistic Locking** with `@Version`.
3. Avoid jumping immediately to `SERIALIZABLE` across the entire database; it drastically increases transaction aborts, retries, and latency.

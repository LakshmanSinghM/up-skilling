# Module 07: Transactions & Concurrency — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: The Double-Spending Race Condition
Two concurrent transactions attempt to withdraw $80 from an account with a starting balance of $100:
- Tx1: `SELECT balance FROM accounts WHERE id = 1;`
- Tx2: `SELECT balance FROM accounts WHERE id = 1;`
- Both see `$100`. Both execute `UPDATE accounts SET balance = balance - 80 WHERE id = 1;`
- Resulting balance is `$20`, but $160 was withdrawn!
Provide two distinct production solutions to eliminate this race condition.

#### Solution 1: Atomic Database Constraint + In-Place Update
```sql
-- Step 1: Enforce physical DB check constraint
ALTER TABLE accounts ADD CONSTRAINT chk_positive_balance CHECK (balance >= 0);

-- Step 2: Atomic update
UPDATE accounts SET balance = balance - 80 WHERE id = 1 AND balance >= 80;
-- Spring inspects rows_affected. If 0, throw InsufficientFundsException!
```

#### Solution 2: Explicit Pessimistic Row Lock (`FOR UPDATE`)
```sql
BEGIN;
SELECT balance FROM accounts WHERE id = 1 FOR UPDATE;
-- Tx2 is suspended until Tx1 completes!
UPDATE accounts SET balance = balance - 80 WHERE id = 1;
COMMIT;
```

---

### Exercise 2: Resolving Deadlocks in a Banking Transfer
Analyze the following deadlock scenario and write an algorithm to prevent it deterministically:
- Thread 1 transfers $50 from Account 10 to Account 20.
- Thread 2 transfers $30 from Account 20 to Account 10.

#### Solution:
Always sort the account IDs and lock them in monotonic ascending order:
```java
public void transfer(Long fromId, Long toId, BigDecimal amount) {
    Long firstLockId = Math.min(fromId, toId);
    Long secondLockId = Math.max(fromId, toId);

    // Both threads will ALWAYS acquire firstLockId first!
    Account first = accountRepository.findWithLock(firstLockId);
    Account second = accountRepository.findWithLock(secondLockId);

    // Perform debit and credit safely without circular wait condition...
}
```

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: How does PostgreSQL implement MVCC compared to MySQL InnoDB, and what are the performance ramifications?
**Answer:**
- **PostgreSQL** creates multiple physical tuple versions directly inside the table heap file. Each tuple has header fields `xmin` (creator transaction) and `xmax` (destroyer transaction). An `UPDATE` writes a new tuple version and marks `xmax` on the old tuple. Readers inspect their snapshot range `xmin:xmax:xip_list` to determine visibility. The major ramification is **Table Bloat**: dead tuples accumulate in the heap, requiring background `VACUUM` processes to scan and reclaim space, which causes CPU and disk write overhead.
- **MySQL InnoDB** modifies rows in place inside the clustered index leaf node and writes previous versions into the **Undo Log** segment. It uses hidden columns `DB_TRX_ID` and `DB_ROLL_PTR`. When a transaction needs an older snapshot, it reads the live row and follows the undo pointer chain backwards. The ramification is that table files do not bloat with dead tuples, but long-running transactions prevent the **Purge Thread** from freeing undo log pages, causing the undo tablespace to balloon.

---

### Q2: What is the purpose of `SELECT ... FOR UPDATE SKIP LOCKED` and how does it prevent contention in message broker architectures?
**Answer:**
In a multi-worker job processing architecture, multiple workers query for pending rows:
- With standard `FOR UPDATE`, Worker 2 blocks behind Worker 1 until Worker 1 commits, serializing processing.
- With `SKIP LOCKED`, Worker 1 locks rows 1–10. When Worker 2 executes the same query, the engine detects that rows 1–10 are locked and **skips them**, instantly returning rows 11–20 to Worker 2 without waiting.
This provides lockless parallelism, enabling linear scale across hundreds of worker pods using a standard relational database as a reliable queue.

---

### Q3: What is "Write Skew", at which isolation level does it occur, and how do you prevent it?
**Answer:**
Write Skew occurs when two concurrent transactions read overlapping state, verify a shared business constraint (e.g., total shifts worked, minimum balance across combined accounts, on-call doctor presence), and then perform mutations on separate, non-overlapping rows that together violate the constraint.
- It occurs under **`REPEATABLE READ`** (and Snapshot Isolation) because neither transaction modifies a row locked by the other.
- It is prevented under **`SERIALIZABLE`** isolation (via Serializable Snapshot Isolation in Postgres or predicate/gap locking in MySQL) or by explicitly locking the common parent entity or range using `SELECT FOR UPDATE`.

# 03. MVCC Internals, Locking Engines & Deadlock Resolution

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain how **Multi-Version Concurrency Control (MVCC)** enables readers to read without blocking writers and writers to write without blocking readers.
- Contrast the physical storage of MVCC versions in **PostgreSQL (In-Heap tuple versions + VACUUM)** versus **MySQL InnoDB (Single row in clustered index + Undo Log chains)**.
- Differentiate between **Record Locks**, **Gap Locks**, and **Next-Key Locks** in MySQL InnoDB.
- Implement production-grade queue processing using **`SELECT ... FOR UPDATE SKIP LOCKED`**.
- Analyze and resolve deadlocks using wait-for graphs, lock timeouts, and deterministic resource ordering.
- Contrast **Optimistic Locking (`@Version`)** and **Pessimistic Locking (`PESSIMISTIC_WRITE`)** in Spring Data JPA.

---

## 2. Multi-Version Concurrency Control (MVCC) Internals

Prior to MVCC, relational databases used Two-Phase Locking (2PL), where any read operation locked the row with a Shared Lock, blocking all writes.

Under MVCC:
- **Readers never block writers.**
- **Writers never block readers.**
- A transaction reads a historical **Snapshot** of the database consistent with its start time.

### A. PostgreSQL MVCC: Tuple Header Pointers (`xmin`, `xmax`)
In PostgreSQL, every row in the heap table contains hidden system attributes:
- `xmin`: The transaction ID ($XID$) that inserted this tuple version.
- `xmax`: The transaction ID that deleted or updated this tuple version (set to 0 if alive).
- `t_ctid`: The physical location `(page, offset)` of the tuple. If updated, points to the newer version of the row.

When an `UPDATE` executes in Postgres:
1. It does **NOT** overwrite the existing row in place.
2. It sets `xmax = current_xid` on the old tuple.
3. It writes a brand new tuple into the heap with `xmin = current_xid, xmax = 0`.
4. If an older transaction is still running, it checks the tuple's `xmin` and `xmax` against its snapshot and continues reading the old version!
5. *Consequence*: PostgreSQL accumulates obsolete dead tuples, requiring **`VACUUM`** to reclaim space.

```mermaid
flowchart TD
    subgraph PostgresMVCC["PostgreSQL In-Heap Multi-Versioning"]
        T1["Tuple Version 1\nxmin: 100 | xmax: 105 | balance: $500\n[Visible to Tx < 105]"]
        T2["Tuple Version 2\nxmin: 105 | xmax: 0 | balance: $400\n[Visible to Tx >= 105]"]
        T1 -->|"t_ctid pointer"| T2
    end
```

### B. MySQL InnoDB MVCC: Undo Log Rollback Segments
In MySQL InnoDB:
1. The table's clustered index always contains **only one copy** of the row: the most recent version!
2. Each clustered index record contains hidden columns:
   - `DB_TRX_ID` (6 bytes): Transaction ID that inserted/updated the row.
   - `DB_ROLL_PTR` (7 bytes): Pointer to the Undo Log segment containing the previous version.
3. When an older transaction needs to read a past snapshot, InnoDB traverses the **Undo Log rollback pointer chain** in memory to reconstruct what the row looked like in the past!
4. *Consequence*: The heap table does not bloat with dead tuples. When transactions finish, background **Purge Threads** free the undo log pages.

```mermaid
flowchart LR
    subgraph MySQLMVCC["MySQL InnoDB Undo Log Chains"]
        LiveRow["Clustered Index Leaf\n[balance: $400 | DB_TRX_ID: 105]\n(Points to Undo Log)"]
        Undo1["Undo Log Page\n[balance: $500 | DB_TRX_ID: 100]"]
        Undo2["Undo Log Page\n[balance: $600 | DB_TRX_ID: 90]"]
        LiveRow -->|DB_ROLL_PTR| Undo1
        Undo1 -->|Roll Pointer| Undo2
    end
```

---

## 3. Locking Mechanics: Shared, Exclusive & Gap Locks

When concurrency cannot be solved by MVCC snapshots alone (e.g. concurrent balance deductions), databases enforce physical locks:

### Basic Lock Types:
- **Shared Lock (S)**: Acquired by `SELECT ... FOR SHARE`. Allows multiple readers; blocks writes.
- **Exclusive Lock (X)**: Acquired by `UPDATE`, `DELETE`, or `SELECT ... FOR UPDATE`. Blocks both reads (with locking) and writes.

### MySQL InnoDB Gap & Next-Key Locks
In MySQL InnoDB, to prevent Phantom Reads at `REPEATABLE READ`, the engine locks index records **and the spaces between them**:

```mermaid
flowchart LR
    R1["Index Key: 10"] --- G1["(Gap: 11..19)"] --- R2["Index Key: 20"] --- G2["(Gap: 21..29)"] --- R3["Index Key: 30"]
```
1. **Record Lock**: Locks the exact index record (e.g., key `20`).
2. **Gap Lock**: Locks the empty space between index records (e.g., between `10` and `20`). Blocks any other transaction from inserting a new row with key `15`!
3. **Next-Key Lock**: A combination of a Record Lock and a Gap Lock on the gap before it: `(10, 20]`.

---

## 4. Modern High-Throughput Queue Pattern: `FOR UPDATE SKIP LOCKED`

In distributed systems, multiple worker nodes often poll a database table for pending jobs.
- If workers use `SELECT ... FOR UPDATE`, all workers queue behind worker 1, causing serial lock contention!
- With **`SKIP LOCKED`**, workers skip locked rows and grab the next available unlocked row instantly:

```sql
-- Worker 1, 2, and 3 can run this concurrently without blocking each other!
BEGIN;

SELECT job_id, payload
FROM background_jobs
WHERE status = 'PENDING'
ORDER BY scheduled_at ASC
LIMIT 10
FOR UPDATE SKIP LOCKED;

-- Process the 10 claimed jobs...

UPDATE background_jobs 
SET status = 'PROCESSED' 
WHERE job_id IN (...);

COMMIT;
```

---

## 5. Deadlocks: Causes, Wait-For Graphs & Prevention

A deadlock occurs when two transactions hold a lock that the other needs in a circular dependency:

```mermaid
sequenceDiagram
    autonumber
    participant T1 as Transaction 1
    participant DB as Database Engine
    participant T2 as Transaction 2

    T1->>DB: Lock Row A (Granted)
    T2->>DB: Lock Row B (Granted)
    T1->>DB: Request Lock Row B (Blocked! Waits for T2)
    T2->>DB: Request Lock Row A (Deadlock Cycle Detected!)
    DB-->>T2: ERROR: deadlock detected (Transaction Aborted & Rolled Back)
    Note over DB,T1: T1 acquires Row B and commits successfully!
```

### How Database Engines Handle Deadlocks:
- Database maintains a directed **Wait-For Graph**.
- Background deadlock detector checks for cycles every few milliseconds (`deadlock_timeout` in Postgres, `innodb_deadlock_detect` in MySQL).
- When a cycle is detected, the engine selects the **Victim** (usually the transaction that has done the least amount of work) and aborts it with an error.

### Prevention Strategies:
1. **Deterministic Resource Ordering**: Always acquire locks on rows in the exact same order (e.g., sort IDs before locking):
   ```sql
   -- Both Tx1 and Tx2 must lock accounts sorted by ID:
   SELECT * FROM accounts WHERE id IN (10, 25) ORDER BY id FOR UPDATE;
   ```
2. **Lock Timeouts**: Set `statement_timeout` or `lock_timeout = '2s'` to prevent threads hanging indefinitely.
3. **NOWAIT Clause**: Use `SELECT ... FOR UPDATE NOWAIT` to fail fast if another transaction holds the lock.

---

## 6. Optimistic vs. Pessimistic Locking in Spring Boot 3

```mermaid
flowchart TD
    subgraph Optimistic["Optimistic Locking (@Version)"]
        O1["Read entity with version = 1"]
        O2["Do business logic in memory (NO database lock held!)"]
        O3["UPDATE table SET balance = ?, version = 2 WHERE id = ? AND version = 1"]
        O4["If rows updated == 0 -> Throw OptimisticLockException!"]
    end

    subgraph Pessimistic["Pessimistic Locking (PESSIMISTIC_WRITE)"]
        P1["SELECT * FROM table WHERE id = ? FOR UPDATE"]
        P2["Acquires exclusive X-lock on row in DB engine"]
        P3["All other transactions wait or fail fast"]
        P4["Update entity and COMMIT to release lock"]
    end
```

### Spring Boot 3 JPA Implementation:

#### A. Optimistic Locking Entity
```java
@Entity
@Table(name = "products")
public class Product {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    private String name;
    private Integer stockQuantity;

    @Version
    private Long version; // Hibernate automatically checks and increments on UPDATE
}
```

#### B. Pessimistic Locking Repository
```java
@Repository
public interface ProductRepository extends JpaRepository<Product, Long> {

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @QueryHints({@QueryHint(name = "jakarta.persistence.lock.timeout", value = "2000")})
    @Query("SELECT p FROM Product p WHERE p.id = :id")
    Optional<Product> findByIdWithLock(@Param("id") Long id);
}
```

---

## 7. Performance & Architectural Trade-offs
- Use **Optimistic Locking** when write contention is low to moderate ($< 5\%$ collisions). It consumes zero database lock resources and scales linearly across read-heavy traffic.
- Use **Pessimistic Locking** (`PESSIMISTIC_WRITE`) or **Atomic Updates** when contention is extreme (e.g., flash sales, ticketing seats, bank ledger balance deductions), where optimistic retries would trigger cascading failures.

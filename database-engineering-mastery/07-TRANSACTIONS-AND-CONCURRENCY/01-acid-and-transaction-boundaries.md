# 01. ACID Guarantees & Transaction Boundaries

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Define the physical mechanics of **Atomicity**, **Consistency**, **Isolation**, and **Durability** (ACID).
- Explain how database storage engines guarantee durability across operating system crashes via the **Write-Ahead Log (WAL)** and **`fsync()`**.
- Trace the lifecycle of transaction states (`ACTIVE`, `PARTIALLY COMMITTED`, `COMMITTED`, `FAILED`, `ABORTED`).
- Implement nested transaction boundaries and partial rollbacks using SQL **`SAVEPOINT`**.
- Configure transaction boundaries in Spring Boot 3 using `@Transactional` and explain proxy propagation mechanics.

---

## 2. The Internal Mechanics of ACID

```mermaid
flowchart TD
    subgraph ACID["ACID Properties & Physical Implementation"]
        A["Atomicity\nAll-or-Nothing execution.\nImplemented via Undo Logs (MySQL) or MVCC Tuple Rollback / pg_xact (Postgres)."]
        C["Consistency\nTransitions database from one valid state to another.\nEnforces Schema constraints, Foreign Keys, and business invariants."]
        I["Isolation\nConcurrent transactions do not see each other's uncommitted mutations.\nImplemented via MVCC + Locks (Shared, Exclusive, Gap)."]
        D["Durability\nCommitted transactions survive server power loss / crashes.\nImplemented via Write-Ahead Log (WAL in Postgres / Redo Log in MySQL) + fsync()."]
    end
```

### A. Atomicity: The All-or-Nothing Guarantee
If a transaction updates 5 tables and crashes on the 5th table:
- **MySQL InnoDB**: Consults the **Undo Log**. The undo segment contains the pre-image (inverse operations: `INSERT` $\rightarrow$ `DELETE`, `UPDATE` $\rightarrow$ reverse `UPDATE`). The engine plays the undo log in reverse to restore the exact original pages.
- **PostgreSQL**: Newly inserted or updated tuples are written to heap pages with an `xmin` equal to the transaction ID ($XID$). When a rollback occurs, PostgreSQL simply marks the transaction status as `ABORTED` in `pg_xact`. Future queries reading the table see that the transaction aborted and ignore those tuples! (They are later cleaned up asynchronously by `VACUUM`).

### B. Durability: The WAL and the `fsync()` Barrier
Writing modified 8KB/16KB data pages directly to random disk sectors during every `COMMIT` would destroy database throughput (random disk I/O bottleneck).

Instead, relational databases utilize **Write-Ahead Logging (WAL)**:
1. When a transaction mutates data, the change is written to an in-memory buffer:
   - PostgreSQL: **WAL Buffer**
   - MySQL InnoDB: **Redo Log Buffer (`innodb_log_buffer_size`)**
2. On `COMMIT`, the database flushes the log buffer to disk **sequentially** using the OS system call `fsync()`.
3. Only after the sequential log write is acknowledged by the physical SSD controller does the database return `COMMIT SUCCESSFUL` to the client.
4. Dirty data pages remain safely in RAM (Buffer Pool) and are flushed asynchronously later by background writer threads (**Checkpointing**).

```mermaid
sequenceDiagram
    autonumber
    actor Client as Java Spring Boot App
    participant Engine as Database Engine
    participant RAM as Buffer Pool (RAM)
    participant WAL as WAL / Redo Log (Disk)
    participant Heap as Data Pages / Tablespace (Disk)

    Client->>Engine: UPDATE accounts SET balance = balance - 100 WHERE id = 1
    Engine->>RAM: Modify Page in Buffer Pool (Marked DIRTY)
    Engine->>RAM: Append change record to WAL Buffer
    Client->>Engine: COMMIT
    Engine->>WAL: Flush WAL Buffer to disk via fsync()
    WAL-->>Engine: fsync confirmed on disk!
    Engine-->>Client: Transaction Committed!
    Note over Engine,Heap: Background Checkpointer flushes dirty pages to Heap later!
```

---

## 3. Transaction Control: Savepoints & Partial Rollbacks

A **Savepoint** defines a bookmark within an active transaction, allowing partial rollback without destroying preceding work:

```sql
BEGIN;

-- Operation 1: Deduct balance
UPDATE accounts SET balance = balance - 500 WHERE account_id = 101;

-- Set a rollback checkpoint
SAVEPOINT sp_before_bonus;

-- Operation 2: Attempt optional promotional credit
UPDATE accounts SET balance = balance + 50 WHERE account_id = 101;
-- Suppose Operation 2 failed validation...

-- Roll back to savepoint (reverts Operation 2, preserves Operation 1!)
ROLLBACK TO SAVEPOINT sp_before_bonus;

-- Savepoint can be released when no longer needed
RELEASE SAVEPOINT sp_before_bonus;

-- Finalize transaction (Operation 1 commits permanently)
COMMIT;
```

---

## 4. Spring Boot 3 `@Transactional` Architecture

In Java Spring Boot, transaction management is powered by Spring AOP proxies:

```mermaid
flowchart LR
    Caller["Client / REST Controller"] --> Proxy["Spring AOP Proxy\n(TransactionInterceptor)"]
    Proxy -->|"1. Open Connection & Set AutoCommit(false)"| TM["PlatformTransactionManager / JpaTransactionManager"]
    Proxy --> Target["Target Service Bean\n(Business Logic Execution)"]
    Target -->|"Throws RuntimeException / Success"| Proxy
    Proxy -->|"2. Commit or Rollback"| TM
    TM --> DB["PostgreSQL / MySQL Physical Connection"]
```

### Production Spring Boot 3 Implementation:
```java
package com.example.dbmastery.transaction.service;

import com.example.dbmastery.transaction.repository.AccountRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;
import java.math.BigDecimal;

@Service
public class BankTransferService {

    private final AccountRepository accountRepository;

    public BankTransferService(AccountRepository accountRepository) {
        this.accountRepository = accountRepository;
    }

    @Transactional(
        propagation = Propagation.REQUIRED,
        isolation = Isolation.READ_COMMITTED,
        timeout = 5, // 5 seconds maximum transaction duration
        rollbackFor = Exception.class
    )
    public void transferFunds(Long fromAccountId, Long toAccountId, BigDecimal amount) {
        if (amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw new IllegalArgumentException("Transfer amount must be strictly positive");
        }

        // Deduct from sender
        int updatedFrom = accountRepository.debitBalance(fromAccountId, amount);
        if (updatedFrom == 0) {
            throw new IllegalStateException("Insufficient funds or sender account not found");
        }

        // Credit to recipient
        int updatedTo = accountRepository.creditBalance(toAccountId, amount);
        if (updatedTo == 0) {
            throw new IllegalStateException("Recipient account not found");
        }
        
        // If any unhandled exception occurs, Spring AOP proxy issues connection.rollback()
    }
}
```

---

## 5. Critical Spring `@Transactional` Pitfalls
1. **Self-Invocation**: Calling `@Transactional public void methodB()` from within the same class (`this.methodB()`) bypasses the Spring AOP proxy! The transaction is **never started**, running in raw autocommit mode.
2. **Checked Exception Trap**: By default, Spring only rolls back on `RuntimeException` and `Error`. If code throws `SQLException` or `IOException`, Spring **commits the transaction anyway**! Always specify `@Transactional(rollbackFor = Exception.class)`.
3. **Long-Running Third-Party HTTP Calls Inside `@Transactional`**: Holding a database connection open while waiting for an external Stripe or Twilio HTTP response exhausts the HikariCP connection pool, starving the entire backend service!

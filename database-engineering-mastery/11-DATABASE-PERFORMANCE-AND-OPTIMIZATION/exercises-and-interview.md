# Module 11: Database Performance & Optimization — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Diagnosing HikariCP Connection Starvation
Your Spring Boot application logs show frequent exceptions:
`SQLTransientConnectionException: ProductionHikariCP - Connection is not available, request timed out after 30005ms`.
However, the database CPU usage is only $12\%$.
1. Explain why connections are starving when database CPU is practically idle.
2. What diagnostic steps and configuration changes should be applied in Spring Boot to isolate the culprit?

#### Solution:
1. Low CPU with high connection starvation indicates that connections are being **held open while waiting for non-database operations** (Connection Leaks). A thread checks out a connection from HikariCP, executes a quick `SELECT`, but remains inside a `@Transactional` block while calling an external REST API (e.g. PayPal, Stripe, SMS gateway), or waiting on a slow external lock. The connection sits idle and blocked, preventing any other thread from using it.
2. **Remediation**:
   - Enable `leak-detection-threshold = 2000` in HikariCP. HikariCP will immediately log a stack trace pointing to the exact Java line holding the connection longer than 2 seconds.
   - Refactor code to separate external HTTP calls from `@Transactional` database methods:
     ```java
     // ANTI-PATTERN:
     @Transactional
     public void processOrder() {
         db.save();
         stripeClient.charge(); // HOLDS DB CONNECTION!
     }

     // OPTIMIZED PATTERN:
     public void processOrder() {
         stripeClient.charge(); // Outside transaction
         orderService.saveOrderInTransaction(); // Short 2ms transaction
     }
     ```

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why does increasing database connection pool size beyond a certain point decrease overall system throughput?
**Answer:**
A physical database server has a fixed number of CPU cores and disk channels. When hundreds of concurrent connections submit queries simultaneously:
1. **CPU Context Switching**: The operating system kernel spends more CPU cycles saving and restoring CPU register state between competing processes/threads than executing actual SQL statements.
2. **Cache Eviction**: Constantly context-switching invalidates CPU L1/L2/L3 hardware caches, degrading memory bandwidth.
3. **Internal Lock Mutex Contention**: Competing threads fight over database engine mutexes (e.g., buffer pool page latches, lock table hash buckets, transaction lists).
By constraining the connection pool to a small number (e.g. $2 \times \text{Cores} + \text{Disk channels}$), each query runs to completion with maximum CPU cache locality, achieving higher Transactions Per Second (TPS) and lower p99 latency.

---

### Q2: How does PgBouncer's "Transaction Pooling" work and what are its technical constraints in Java Spring Boot applications?
**Answer:**
Under Transaction Pooling, PgBouncer assigns a physical server connection to a client only when a transaction begins (`BEGIN` or first query) and returns the physical connection to the pool immediately upon `COMMIT` or `ROLLBACK`. The client keeps its local TCP socket open, but the underlying database connection is shared among thousands of clients.
- **Constraints**:
  1. **Prepared Statements**: Prepared statements are session-scoped in PostgreSQL. By default, statement preparation fails across multiplexed transactions unless `server_reset_query` is used or Spring Boot/pgjdbc uses nameless prepared statements.
  2. **Session State**: Features like `SET search_path`, temporary tables, and advisory locks scoped to the session cannot be safely used, as subsequent queries may run on a different physical connection. Applications must use `SET LOCAL` scoped strictly to transactions.

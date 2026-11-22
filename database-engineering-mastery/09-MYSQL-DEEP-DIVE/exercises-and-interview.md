# Module 09: MySQL Deep Dive — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Diagnosing Buffer Pool Thrashing
Your production MySQL server experiences sudden latency spikes from 2ms to 450ms whenever an internal business reporting query runs at midnight.
1. Explain what happens to the Buffer Pool during this query.
2. What InnoDB parameter prevents analytical queries from evicting hot OLTP data, and how does it work?

#### Solution:
1. The reporting query performs a full table scan across hundreds of gigabytes of cold data. If pages are immediately treated as hot, they displace transactional rows (active users, session tokens, shopping carts) from the Buffer Pool, forcing subsequent user queries to wait for slow physical SSD reads.
2. **`innodb_old_blocks_time` (Default: 1000ms)**.
   - InnoDB splits the Buffer Pool LRU list into a Young sublist (new/hot) and an Old sublist (cold).
   - New pages from the reporting scan are placed at the head of the Old sublist.
   - A page is only promoted to the Young sublist if it is re-accessed **after** `innodb_old_blocks_time` milliseconds have passed. Because a table scan reads pages once and moves on, all cold pages remain in the Old sublist and quickly expire without ever evicting the hot transactional data in the Young sublist.

---

### Exercise 2: Eliminating Double Seeks with Covering Indexes
Given the schema:
```sql
CREATE TABLE orders (
    order_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    customer_id BIGINT NOT NULL,
    order_date TIMESTAMP NOT NULL,
    total_amount DECIMAL(12, 2) NOT NULL,
    status VARCHAR(32) NOT NULL,
    INDEX idx_cust (customer_id)
) ENGINE=InnoDB;
```
For the query:
```sql
SELECT order_id, customer_id, order_date, total_amount 
FROM orders 
WHERE customer_id = 42 
ORDER BY order_date DESC;
```
1. Explain the step-by-step lookup path of the current `idx_cust` index.
2. Refactor the index so that it executes with 0 clustered index lookups and eliminates an in-memory sort.

#### Solution:
1. Current path:
   - Seeks `idx_cust` leaf node matching `customer_id = 42`.
   - Extracts the primary key `order_id`.
   - Traverses the Clustered Index (Primary Key B+Tree) for each matching row to fetch `order_date` and `total_amount` (Bookmark Lookup / Double Seek).
   - Collects rows in memory and executes a `filesort` to satisfy `ORDER BY order_date DESC`.
2. Optimized Covering Index:
```sql
CREATE INDEX idx_orders_cust_date_amount ON orders (customer_id, order_date DESC, total_amount);
```
- Fully satisfies `customer_id` filter and `order_date DESC` sort directly from the secondary index tree.
- `total_amount` is covered in the leaf node, and `order_id` is automatically present in the secondary index leaf because it is the Primary Key.
- Zero bookmark lookups and zero `filesort`!

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: What is the purpose of the MySQL InnoDB Doublewrite Buffer and why doesn't Redo Logging make it redundant?
**Answer:**
Operating systems write in 4 KB sectors, whereas InnoDB writes in 16 KB pages. If power is lost after writing only 4 KB or 8 KB, the page on disk is left partially written (a "torn page").
Redo log records cannot recover a torn page because Redo Log entries are physical-logical deltas (e.g. "change offset 40 from value X to Y"), which assume the underlying base page is structurally intact. If the page's internal structure and checksum are corrupted, applying a delta fails.
The Doublewrite Buffer solves this by writing the full 16 KB page to a contiguous disk buffer before writing it to the actual tablespace. If a crash tears the tablespace page, InnoDB recovers the pristine 16 KB image from the Doublewrite Buffer, restores it, and then applies redo log records normally.

---

### Q2: How does the internal Two-Phase Commit (2PC) between MySQL's Redo Log and Binary Log work, and what happens if the server crashes in between?
**Answer:**
MySQL uses an internal XA/2PC coordinator to ensure the InnoDB storage engine (Redo Log) and the server SQL layer (Binlog) stay strictly consistent:
1. **Prepare Phase**: InnoDB writes changes to the Redo Log and marks the transaction as `PREPARED`. Redo Log is fsynced to disk.
2. **Commit Phase**: The MySQL server writes the transaction to the Binary Log and fsyncs (`sync_binlog=1`). Then, InnoDB marks the transaction as `COMMITTED` in the Redo Log.
- **Crash Recovery**: If MySQL crashes after the Prepare phase:
  - It inspects the Binary Log.
  - If the transaction's `XID` is present in the Binlog, MySQL commits the transaction in InnoDB (ensuring primary and replicas match).
  - If the transaction's `XID` is missing from the Binlog, MySQL rolls back the transaction in InnoDB via the Undo Log.

---

### Q3: What is a Next-Key Lock in InnoDB and what specific problem does it solve?
**Answer:**
A Next-Key Lock is the combination of a **Record Lock** on an index record plus a **Gap Lock** on the gap preceding that index record: interval `(previous_key, current_key]`.
Under the `REPEATABLE READ` isolation level, Next-Key Locking prevents **Phantom Reads**. When a transaction locks a range of rows using `SELECT ... FOR UPDATE`, without gap locking another transaction could insert a new row into the empty space between existing records. The Next-Key Lock locks both the records and the intervals between them, preventing concurrent insertions from creating phantom rows.

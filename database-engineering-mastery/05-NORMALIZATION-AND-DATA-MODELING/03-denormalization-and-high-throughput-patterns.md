# 03. Strategic Denormalization & High-Throughput Patterns

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Evaluate the exact performance cost of multi-table joins in high-QPS systems.
- Identify the three legitimate enterprise patterns for intentional denormalization: **Precomputed Aggregates**, **Read-Heavy Lookups**, and **Historical Snapshotting**.
- Prevent data divergence and corruption when storing duplicate values across tables.
- Compare Online Transaction Processing (OLTP) normalized models with Online Analytical Processing (OLAP) dimensional Star/Snowflake schemas.

---

## 2. Why Pure 3NF Fails at 100,000 QPS

```mermaid
flowchart TD
    subgraph NormalizedJoin["Pure 3NF Query: 5-Table Join at 50,000 QPS"]
        Q1["SELECT * FROM orders\nJOIN customers ON ...\nJOIN addresses ON ...\nJOIN order_items ON ...\nJOIN products ON ..."]
        Q1 --> CBO["Cost-Based Optimizer: Evaluates 5! = 120 Join Combinations"]
        CBO --> HashJoins["Performs Multiple Hash Joins & Nested Loops in RAM"]
        HashJoins --> HighCPU["High CPU Usage & Buffer Pool Thrashing!"]
    end

    subgraph DenormalizedRead["Denormalized Query: Single-Table Seek"]
        Q2["SELECT customer_name, shipping_address, items_summary\nFROM orders_flat WHERE order_id = ?"]
        Q2 --> DirectSeek["Direct Primary Key B+Tree Seek (0.5ms)"]
        DirectSeek --> LowCPU["Near-Zero CPU Overhead & Instant Latency!"]
    end

    style NormalizedJoin fill:#ffebee,stroke:#c62828,stroke-width:2px
    style DenormalizedRead fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
```

---

## 3. The Three Legitimate Enterprise Denormalization Patterns

### Pattern 1: Historical Snapshotting (Immutable Business Records)
When an order is placed, storing only `product_id` and querying `products.price` during invoice generation is a **catastrophic bug**: if the merchant changes the product price next month, all historical invoices retroactively change!
- *Rule:* Always duplicate and snapshot the `unit_price`, `shipping_address`, and `tax_rate` into the `order_items` table at the moment of order placement.

### Pattern 2: Precomputed Aggregate Counters
Instead of executing `SELECT COUNT(*) FROM order_items WHERE order_id = ?` on every page load:
- Store `item_count INT NOT NULL DEFAULT 0` on the `orders` table. Increment and decrement it via atomic database triggers or application transactions.

### Pattern 3: Duplicating Low-Volatility Read Lookups
Duplicating a product's name or author's username into the comment or review table to avoid joins on social feeds.

---

## 4. Key Takeaways & Best Practices
- [x] **Normalize first for write integrity; denormalize selectively for measured read performance.**
- [x] Always freeze historical prices, addresses, and tax rates as independent snapshot columns.
- [x] Use database transactions or CDC event streams to synchronize denormalized counters and prevent drift.

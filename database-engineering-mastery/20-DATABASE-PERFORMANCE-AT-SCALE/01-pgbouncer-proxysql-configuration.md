# Module 20: Database Performance at Scale

## Learning Objectives
Master connection multiplexing with PgBouncer and ProxySQL, resolve lock contention, implement efficient pagination, and handle bulk operations at scale.

---

## 01 — PgBouncer and ProxySQL Configuration

### PgBouncer

**What it is:** A lightweight PostgreSQL connection pooler that sits between the application and PostgreSQL, multiplexing many client connections into a few server connections.

**Why it matters:** PostgreSQL creates a new OS process per connection. At 500+ concurrent connections, the overhead (memory, context switching) degrades throughput. PgBouncer maintains a small pool of real PostgreSQL connections and queues client requests.

**Pooling modes:**

| Mode | Connection Reuse | Server-Side Session State |
|------|-----------------|--------------------------|
| **Session** | Per client session | Preserved — `SET`, temp tables work |
| **Transaction** | Per transaction | Reset after each transaction |
| **Statement** | Per statement | Only for simple, stateless queries |

```ini
# pgbouncer.ini — production-grade configuration
[databases]
app_db = host=postgres-primary port=5432 dbname=app

[pgbouncer]
listen_port = 6432
listen_addr = *
auth_type = md5
auth_file = /etc/pgbouncer/userlist.txt

pool_mode = transaction        # transaction-level pooling
max_client_conn = 2000         # total clients PgBouncer accepts
default_pool_size = 20         # server connections per user+database pair
reserve_pool_size = 5          # extra connections for emergencies
reserve_pool_timeout = 3

server_idle_timeout = 600      # close idle server connections after 10m
client_idle_timeout = 300      # close idle client connections after 5m
server_connect_timeout = 10

# Health check
server_check_query = SELECT 1
server_check_delay = 30
```

```yaml
# Spring Boot HikariCP pointing to PgBouncer
spring:
  datasource:
    url: jdbc:postgresql://pgbouncer-host:6432/app_db
    hikari:
      maximum-pool-size: 10         # HikariCP pool to PgBouncer
      minimum-idle: 5
      connection-timeout: 3000
      # Disable preparedStatementCache in transaction mode
      data-source-properties:
        prepareThreshold: 0         # disable server-side prepared statements
        preparedStatementCacheQueries: 0
```

> **Important:** In transaction pooling mode, server-side prepared statements (`prepareThreshold > 0`) cause errors because the connection may change between prepare and execute. Set `prepareThreshold=0` or use `pgBouncer` prepared statement tracking.

---

### ProxySQL

**What it is:** A MySQL-compatible proxy that provides connection pooling, query routing, read/write splitting, query caching, and query rewriting.

**Why it matters:** ProxySQL can route `SELECT` queries to replicas and `INSERT/UPDATE/DELETE` to the primary — transparently, without application code changes.

```sql
-- ProxySQL Admin interface (port 6032)

-- Define backend MySQL servers
INSERT INTO mysql_servers(hostgroup_id, hostname, port, weight)
VALUES
    (10, 'mysql-primary', 3306, 1),     -- hostgroup 10 = writes
    (20, 'mysql-replica-1', 3306, 100), -- hostgroup 20 = reads
    (20, 'mysql-replica-2', 3306, 100);

-- Query routing rules
INSERT INTO mysql_query_rules(rule_id, active, match_pattern, destination_hostgroup, apply)
VALUES
    (1, 1, '^SELECT.*FOR UPDATE',  10, 1),  -- SELECT...FOR UPDATE → primary
    (2, 1, '^SELECT',              20, 1),  -- other SELECTs → replicas
    (3, 1, '.*',                   10, 1);  -- everything else → primary

-- User configuration
INSERT INTO mysql_users(username, password, default_hostgroup)
VALUES ('app_user', 'password', 10);

LOAD MYSQL SERVERS TO RUNTIME; SAVE MYSQL SERVERS TO DISK;
LOAD MYSQL QUERY RULES TO RUNTIME; SAVE MYSQL QUERY RULES TO DISK;
LOAD MYSQL USERS TO RUNTIME; SAVE MYSQL USERS TO DISK;
```

---

## 02 — Lock Contention and Hot Rows

### Identifying Lock Contention

```sql
-- PostgreSQL: active lock waits
SELECT
    blocked.pid AS blocked_pid,
    blocked.query AS blocked_query,
    blocking.pid AS blocking_pid,
    blocking.query AS blocking_query,
    blocked.wait_event_type,
    blocked.wait_event
FROM pg_stat_activity AS blocked
JOIN pg_stat_activity AS blocking
    ON blocking.pid = ANY(pg_blocking_pids(blocked.pid))
WHERE blocked.wait_event_type = 'Lock';

-- MySQL: show lock waits
SELECT
    r.trx_id AS waiting_trx_id,
    r.trx_query AS waiting_query,
    b.trx_id AS blocking_trx_id,
    b.trx_query AS blocking_query
FROM information_schema.innodb_lock_waits w
JOIN information_schema.innodb_trx b ON b.trx_id = w.blocking_trx_id
JOIN information_schema.innodb_trx r ON r.trx_id = w.requesting_trx_id;
```

### Hot Row Problem: Counter Updates

The classic hot-row problem: a single row (like an inventory counter or view count) is updated by thousands of concurrent requests, causing lock contention.

```sql
-- BAD: single row, all updates contend on it
UPDATE products SET stock_count = stock_count - 1 WHERE id = 42;

-- STRATEGY 1: Counter table sharding (write to N shards, read as sum)
-- Shard table has N rows per product
CREATE TABLE stock_shards (
    product_id BIGINT,
    shard_id   INT,         -- 0 to N-1
    delta      INT,
    PRIMARY KEY (product_id, shard_id)
);

-- Write to a random shard (reduces contention N×)
INSERT INTO stock_shards (product_id, shard_id, delta)
VALUES (42, FLOOR(RANDOM() * 16), -1)  -- 16 shards
ON CONFLICT (product_id, shard_id)
DO UPDATE SET delta = stock_shards.delta + EXCLUDED.delta;

-- Read: sum all shards
SELECT SUM(delta) + initial_stock FROM stock_shards
WHERE product_id = 42;
```

```java
// STRATEGY 2: Optimistic locking with retry
@Entity
class Product {
    @Id Long id;
    int stockCount;

    @Version               // JPA optimistic lock
    Long version;
}

@Service
class InventoryService {
    @Retryable(value = OptimisticLockException.class, maxAttempts = 3)
    @Transactional
    public void decrementStock(Long productId) {
        Product product = repository.findById(productId).orElseThrow();
        if (product.getStockCount() <= 0) throw new OutOfStockException();
        product.setStockCount(product.getStockCount() - 1);
        // OptimisticLockException thrown here if another tx won the race
    }
}
```

---

## 03 — Pagination at Scale

### Why OFFSET Degrades

```sql
-- BAD: O(N) — database scans and discards 100,000 rows
SELECT * FROM orders ORDER BY created_at DESC LIMIT 20 OFFSET 100000;

-- EXPLAIN shows full sequential or index scan to position N
```

### Keyset (Cursor) Pagination — O(1)

```sql
-- First page
SELECT id, created_at, total
FROM orders
WHERE user_id = 123
ORDER BY created_at DESC, id DESC
LIMIT 20;
-- Last row: created_at='2024-01-10 15:30:00', id=99850

-- Next page — no OFFSET, seeks directly to cursor
SELECT id, created_at, total
FROM orders
WHERE user_id = 123
  AND (created_at, id) < ('2024-01-10 15:30:00', 99850)  -- row-value comparison
ORDER BY created_at DESC, id DESC
LIMIT 20;

-- Index to support this:
CREATE INDEX idx_orders_user_created ON orders(user_id, created_at DESC, id DESC);
```

```java
// Spring Data — keyset pagination with cursor
@Query("""
    SELECT o FROM Order o
    WHERE o.userId = :userId
      AND (o.createdAt < :cursorDate OR (o.createdAt = :cursorDate AND o.id < :cursorId))
    ORDER BY o.createdAt DESC, o.id DESC
    """)
List<Order> findNextPage(
    @Param("userId") Long userId,
    @Param("cursorDate") LocalDateTime cursorDate,
    @Param("cursorId") Long cursorId,
    Pageable pageable
);
```

---

## 04 — Bulk Operations

### PostgreSQL COPY (Fastest Bulk Load)

```sql
-- COPY from file (server-side, fastest)
COPY orders (user_id, total, status, created_at)
FROM '/tmp/orders.csv'
WITH (FORMAT CSV, HEADER TRUE, NULL 'NULL');

-- COPY from stdin (client-side)
COPY orders (user_id, total) FROM STDIN WITH (FORMAT BINARY);
```

```java
// JDBC COPY via PgConnection
try (Connection conn = dataSource.getConnection()) {
    CopyManager cm = conn.unwrap(PGConnection.class).getCopyAPI();
    try (InputStream csv = new BufferedInputStream(new FileInputStream("orders.csv"))) {
        long rows = cm.copyIn(
            "COPY orders (user_id, total, status) FROM STDIN WITH (FORMAT CSV, HEADER)",
            csv
        );
        System.out.println("Loaded: " + rows + " rows");
    }
}
```

### Batch Insert (JDBC)

```java
// Batch INSERT — far fewer round trips than individual inserts
@Transactional
public void bulkInsert(List<Order> orders) {
    jdbcTemplate.batchUpdate(
        "INSERT INTO orders (user_id, total, status, created_at) VALUES (?, ?, ?, ?)",
        new BatchPreparedStatementSetter() {
            @Override
            public void setValues(PreparedStatement ps, int i) throws SQLException {
                Order o = orders.get(i);
                ps.setLong(1, o.getUserId());
                ps.setBigDecimal(2, o.getTotal());
                ps.setString(3, o.getStatus().name());
                ps.setTimestamp(4, Timestamp.valueOf(o.getCreatedAt()));
            }
            @Override
            public int getBatchSize() { return orders.size(); }
        }
    );
}
```

---

## 05 — Table Bloat and Maintenance

```sql
-- Check table bloat in PostgreSQL
SELECT
    relname AS table_name,
    n_live_tup,
    n_dead_tup,
    ROUND(n_dead_tup::NUMERIC / NULLIF(n_live_tup + n_dead_tup, 0) * 100, 2) AS dead_pct,
    last_autovacuum,
    last_autoanalyze
FROM pg_stat_user_tables
ORDER BY n_dead_tup DESC;

-- Manual VACUUM and ANALYZE (non-blocking)
VACUUM ANALYZE orders;

-- Rebuild index without blocking reads/writes
REINDEX TABLE CONCURRENTLY orders;    -- PostgreSQL 12+
CREATE INDEX CONCURRENTLY idx_new ON orders(user_id, created_at);

-- Tune autovacuum aggressively for high-write tables
ALTER TABLE orders SET (
    autovacuum_vacuum_scale_factor = 0.01,     -- vacuum when 1% of rows are dead (default 20%)
    autovacuum_analyze_scale_factor = 0.005,   -- analyze at 0.5% change
    autovacuum_vacuum_cost_delay = 2           -- less throttling
);
```

---

## Exercises

1. Configure PgBouncer in transaction mode for a Spring Boot app. Measure connection count at 500 concurrent users with and without PgBouncer.
2. Reproduce a hot-row contention scenario on an inventory table. Implement shard-based counter mitigation.
3. Compare query time for OFFSET pagination vs keyset pagination on a table with 10M rows.
4. Load 1 million rows using JDBC batch insert vs PostgreSQL COPY. Record elapsed time for each.
5. Find the 5 tables with the most dead tuples in a PostgreSQL database. Run VACUUM ANALYZE and check improvement.

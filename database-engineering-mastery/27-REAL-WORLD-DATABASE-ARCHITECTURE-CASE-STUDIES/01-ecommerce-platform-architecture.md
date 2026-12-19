# Case Study 01: High-Concurrency E-Commerce Order & Inventory Platform

## 1. Requirements & Traffic Profile
- **Scale:** 10M registered users, 1M DAU, 50,000 peak QPS reads (catalog/product pages), 2,500 peak TPS writes (orders, stock reservations, cart updates).
- **SLAs:** Product view p99 < 25 ms; Checkout commit p99 < 150 ms; **Zero overselling** of limited inventory during flash sales.

## 2. Production Architecture

```mermaid
flowchart LR
    Client["Web / Mobile"] --> Gateway["Spring Boot 3 API"]
    Gateway -->|"Catalog Reads (95% hit)"| Redis["Redis 7.2 Cluster (Cache-Aside)"]
    Gateway -->|"Catalog Misses"| PG_Rep["PostgreSQL Read Replicas"]
    Gateway -->|"Orders + Outbox (ACID)"| PG_Pri["PostgreSQL 16 Primary (Partitioned)"]
    PG_Pri -->|"Debezium WAL"| Kafka["Apache Kafka"]
    Kafka --> Search["Elasticsearch (Product Search)"]
    Kafka --> Analytics["ClickHouse (BI / Sales)"]
```

## 3. Core Database Schema (PostgreSQL 16+)

```sql
CREATE TABLE products (
    product_id   BIGINT PRIMARY KEY,
    sku          VARCHAR(64) NOT NULL UNIQUE,
    name         VARCHAR(255) NOT NULL,
    price_cents  BIGINT NOT NULL CHECK (price_cents >= 0),
    attributes   JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_products_attrs_gin ON products USING GIN (attributes);

-- Inventory separated from product catalog to avoid lock contention on hot stock updates
CREATE TABLE inventory (
    product_id   BIGINT PRIMARY KEY REFERENCES products(product_id),
    available    INT NOT NULL CHECK (available >= 0),
    reserved     INT NOT NULL DEFAULT 0 CHECK (reserved >= 0),
    version      BIGINT NOT NULL DEFAULT 0
);

-- Orders partitioned monthly by created_at for instant retention & fast range scans
CREATE TABLE orders (
    order_id     BIGINT NOT NULL,
    user_id      BIGINT NOT NULL,
    status       VARCHAR(24) NOT NULL CHECK (status IN ('PENDING', 'PAID', 'SHIPPED', 'CANCELLED')),
    total_cents  BIGINT NOT NULL CHECK (total_cents >= 0),
    idempotency_key VARCHAR(64) NOT NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (order_id, created_at),
    UNIQUE (user_id, idempotency_key, created_at)
) PARTITION BY RANGE (created_at);

CREATE TABLE orders_2025_01 PARTITION OF orders
    FOR VALUES FROM ('2025-01-01') TO ('2025-02-01');

CREATE INDEX idx_orders_user_cursor ON orders (user_id, created_at DESC, order_id DESC);
```

## 4. Preventing Overselling (Atomic Conditional Update)
Instead of `SELECT available` -> check in Java -> `UPDATE`, execute an atomic single-statement reservation:
```sql
UPDATE inventory
SET available = available - :qty,
    reserved  = reserved + :qty,
    version   = version + 1
WHERE product_id = :productId
  AND available >= :qty
RETURNING available, reserved;
```
If 0 rows return, throw `OutOfStockException` immediately—zero race conditions, zero read-modify-write anomalies.

## 5. Architectural Decisions & Trade-Offs
- **Why PostgreSQL + Redis instead of NoSQL for orders?** Orders and inventory require strict ACID invariants (`available >= 0`) and multi-table consistency with the `outbox_events` table.
- **Why NOT shard PostgreSQL from Day 1?** At 2,500 write TPS and monthly partitioning (`orders_YYYY_MM`), a single properly indexed PostgreSQL primary with PgBouncer handles the write load cleanly while keeping cross-table joins and ACID outbox intact.
- **Why separate `inventory` from `products`?** Product metadata is cached heavily in Redis and rarely changes; `inventory` is high-churn and row-locked during checkouts. Separating them prevents `products` table bloat.

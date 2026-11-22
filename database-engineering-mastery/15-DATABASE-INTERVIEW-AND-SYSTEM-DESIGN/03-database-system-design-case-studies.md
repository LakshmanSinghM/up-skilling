# 03. Production Database System Design Case Studies

---

## 1. Case Study 1: URL Shortener Database Architecture (Bitly Scale)

### Functional & Non-Functional Requirements:
- **Write Volume**: 100 Million URLs shortened per day ($\approx 1,160 \text{ writes/sec}$, Peak: $3,000 \text{ TPS}$).
- **Read Volume**: 1 Billion redirections per day ($\approx 11,600 \text{ reads/sec}$, Peak: $30,000 \text{ QPS}$).
- **Read-to-Write Ratio**: $10 : 1$.
- **Latency SLA**: Redirection $p99 < 5\text{ ms}$.
- **Storage**: 5-year retention.

```mermaid
flowchart TD
    Client["Client Browser"] --> CDN["CloudFront / Cloudflare Edge Cache"]
    CDN -->|Cache Miss| LB["Application Load Balancer"]
    LB --> App["Spring Boot URL Service"]
    App --> Redis[("Redis Cluster (LRU Hot Cache - 20% working set)")]
    Redis -->|Cache Miss| DBRouter["Consistent Hashing Shard Router"]
    DBRouter --> S1[("Postgres Shard 1 (ID 0..2B)")]
    DBRouter --> S2[("Postgres Shard 2 (ID 2B..4B)")]
    DBRouter --> S3[("Postgres Shard 3 (ID 4B..6B)")]
```

### Relational Schema & Base62 Encoding:
```sql
CREATE TABLE short_urls (
    id              BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    short_code      VARCHAR(10) NOT NULL UNIQUE,
    original_url    TEXT NOT NULL,
    user_id         BIGINT NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at      TIMESTAMPTZ
);
CREATE INDEX idx_urls_short_code ON short_urls(short_code);
```
- **Base62 Encoding**: An 8-character Base62 string (`[a-zA-Z0-9]`) provides $62^8 \approx 218 \text{ Trillion}$ distinct combinations.
- **Cache Strategy**: Redis stores `Key: short_code` $\rightarrow$ `Value: original_url` with 30-day TTL. $90\%$ of read traffic terminates at Redis with $< 1\text{ms}$ latency.

---

## 2. Case Study 2: High-Concurrency Flash Sale Inventory Ledger

### The Challenge:
10,000 users attempt to purchase **100 units** of a limited-edition smartphone within 2 seconds.
- Prevent overselling (zero negative stock).
- Avoid database connection pool starvation and deadlock collapse.

```mermaid
sequenceDiagram
    autonumber
    actor User as 10,000 Concurrent Buyers
    participant Redis as Redis (Atomic Lua Script)
    participant Kafka as Apache Kafka
    participant Worker as Java Ledger Worker
    participant DB as PostgreSQL Inventory Ledger

    User->>Redis: POST /orders/reserve (item_id: 101)
    Note over Redis: Atomic Lua Script: if stock >= qty then stock = stock - qty return OK
    Redis-->>User: Reservation Confirmed (Token: res_9812)
    Redis->>Kafka: Publish ReservationEvent (order_id, token, item_id)
    Note over User: 9,900 users get immediate 'SOLD OUT' without touching Postgres!
    Kafka->>Worker: Consume ReservationEvent
    Worker->>DB: Atomic Ledger INSERT
    DB-->>Worker: Committed (ACID Durability)
```

### PostgreSQL Ledger Table Design:
```sql
CREATE TABLE inventory (
    item_id         BIGINT PRIMARY KEY,
    available_stock INTEGER NOT NULL CHECK (available_stock >= 0),
    version         BIGINT NOT NULL DEFAULT 0
);

CREATE TABLE inventory_reservations (
    reservation_id  UUID PRIMARY KEY,
    item_id         BIGINT NOT NULL REFERENCES inventory(item_id),
    user_id         BIGINT NOT NULL,
    quantity        INTEGER NOT NULL CHECK (quantity > 0),
    status          VARCHAR(30) NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- In-place atomic deduction (Engine row-lock prevents race conditions)
UPDATE inventory 
SET available_stock = available_stock - 1 
WHERE item_id = 101 AND available_stock >= 1;
```

---

## 3. Case Study 3: Real-Time Driver Matching System (Ride-Hailing)

### The Challenge:
- 500,000 active drivers sending GPS coordinates every 4 seconds ($125,000 \text{ writes/sec}$).
- Passengers querying for nearest 5 available drivers within a 3 km radius.

```mermaid
flowchart TD
    Driver["500,000 Drivers (GPS ping every 4s)"] --> Gateway["API Gateway"]
    Gateway --> RedisGeo[("Redis Geo (GEOADD / GEORADIUS)\nIn-Memory Spatial Index")]
    
    Passenger["Passenger (Request Ride)"] --> Gateway
    Gateway --> Matcher["Matching Service"]
    Matcher --> RedisGeo
    RedisGeo -->|Sub-millisecond Coordinates| Matcher
    
    subgraph ColdStorage["Asynchronous Historical Pipeline"]
        Gateway --> Kafka[("Kafka Topic: driver_telemetry")]
        Kafka --> Flink["Apache Flink Stream"]
        Flink --> Timescale[("TimescaleDB / PostgreSQL PostGIS\n(Long-term driver trip history)")]
    end
```

### Architectural Separation:
1. **Live Matching Tier**: **Redis Geo** (`GEOADD`, `GEORADIUS`). Handles $125,000 \text{ writes/sec}$ entirely in RAM without disk write amplification.
2. **Historical & Settlement Tier**: Completed trips and driver payouts are written to **PostgreSQL with PostGIS** for ACID accounting and route auditing.

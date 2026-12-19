# Module 22: Database CDC & Event Streaming with Kafka & Debezium

## 1. Learning Objectives
- Contrast polling, dual-writes, and log-based Change Data Capture (CDC).
- Understand PostgreSQL Logical Decoding (WAL + `pgoutput`) and MySQL Binlog (`ROW` format) mechanics.
- Implement the **Transactional Outbox Pattern** to guarantee atomic DB + Kafka event publishing.
- Build idempotent Spring Boot Kafka consumers handling at-least-once delivery semantics.

## 2. Prerequisites
- Module 08 (PostgreSQL WAL), Module 09 (MySQL Binlog), Module 12 (Distributed Transactions & Sagas).

## 3. Beginner Explanation
When an `Order` is saved in PostgreSQL, you often also need to notify Kafka so billing, email, and search indexes update. If your Java code saves to PostgreSQL and then calls `kafkaTemplate.send()`, a crash between those two steps leaves the database updated but Kafka unaware (the **Dual-Write Problem**). CDC solves this by tailing the database's own commit log (`WAL` or `binlog`) directly into Kafka—turning the database into the single source of truth.

## 4. Internal Working & Architecture

```mermaid
flowchart LR
    App["Spring Boot Service"] -->|"1. ACID TX: INSERT orders + INSERT outbox_events"| PG[("PostgreSQL 16 (WAL)")]
    PG -->|"2. Logical Replication Slot (pgoutput)"| Debezium["Debezium Connector (Kafka Connect)"]
    Debezium -->|"3. Produce Event (key=aggregate_id)"| Kafka["Apache Kafka Topic: outbox.event.Order"]
    Kafka -->|"4. Consume + Idempotency Check"| Consumer["Downstream Consumer (Billing / Search / Cache)"]
```

### PostgreSQL vs MySQL CDC Internals
| Aspect | PostgreSQL (Debezium) | MySQL (Debezium) |
|--------|----------------------|------------------|
| **Source Log** | Write-Ahead Log (WAL) | Binary Log (`binlog`) |
| **Required Config** | `wal_level = logical` | `binlog_format = ROW`, `binlog_row_image = FULL` |
| **Decoding Plugin** | `pgoutput` (built-in since PG 10) | Native binlog client protocol |
| **Offset / Retention Guard** | **Replication Slot** (pins WAL until consumed!) | GTID + `binlog_expire_logs_seconds` |
| **Failure Danger** | Dead consumer -> unconsumed slot -> **disk fills up with WAL!** | Binlog purged before Debezium reads -> requires full re-snapshot |

> **Production Warning:** In PostgreSQL, always configure `max_slot_wal_keep_size` (PG 13+) and alert on `pg_replication_slots.active = false` so a dead Debezium connector cannot fill your primary's disk.

## 5. PostgreSQL & MySQL Outbox DDL

### PostgreSQL 16+
```sql
CREATE TABLE outbox_events (
    id             UUID PRIMARY KEY,
    aggregate_type VARCHAR(64) NOT NULL,  -- e.g., 'Order'
    aggregate_id   VARCHAR(64) NOT NULL,  -- used as Kafka partition key for strict ordering
    event_type     VARCHAR(64) NOT NULL,  -- e.g., 'OrderCreated'
    payload        JSONB NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Debezium Outbox Event Router SMT reads and routes by aggregate_type/id,
-- and we periodically purge or partition-drop old outbox rows.
CREATE INDEX idx_outbox_created_at ON outbox_events (created_at);
```

### MySQL 8.4 LTS
```sql
CREATE TABLE outbox_events (
    id             CHAR(36) PRIMARY KEY,
    aggregate_type VARCHAR(64) NOT NULL,
    aggregate_id   VARCHAR(64) NOT NULL,
    event_type     VARCHAR(64) NOT NULL,
    payload        JSON NOT NULL,
    created_at     TIMESTAMP(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
    INDEX idx_outbox_created_at (created_at)
) ENGINE=InnoDB;
```

## 6. Debezium Connector Configuration (Outbox Event Router)

```json
{
  "name": "orders-outbox-connector",
  "config": {
    "connector.class": "io.debezium.connector.postgresql.PostgresConnector",
    "database.hostname": "postgres-primary",
    "database.port": "5432",
    "database.user": "debezium",
    "database.password": "${file:/secrets/db.properties:password}",
    "database.dbname": "orders_db",
    "topic.prefix": "orders",
    "table.include.list": "public.outbox_events",
    "plugin.name": "pgoutput",
    "slot.name": "orders_outbox_slot",
    "transforms": "outbox",
    "transforms.outbox.type": "io.debezium.transforms.outbox.EventRouter",
    "transforms.outbox.table.field.event.key": "aggregate_id",
    "transforms.outbox.route.by.field": "aggregate_type",
    "transforms.outbox.route.topic.replacement": "events.${routedByValue}"
  }
}
```

## 7. Java / Spring Boot Implementation (Atomic Outbox + Idempotent Consumer)

```java
package com.example.db.cdc;

import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.kafka.support.KafkaHeaders;
import org.springframework.messaging.handler.annotation.Header;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
public class OrderOutboxService {

    private final OrderRepository orderRepo;
    private final OutboxRepository outboxRepo;

    public OrderOutboxService(OrderRepository orderRepo, OutboxRepository outboxRepo) {
        this.orderRepo = orderRepo;
        this.outboxRepo = outboxRepo;
    }

    @Transactional
    public Order placeOrder(CreateOrderCmd cmd) {
        Order order = orderRepo.save(Order.create(cmd));

        // Same ACID transaction: either BOTH commit or BOTH roll back
        OutboxEvent event = new OutboxEvent(
            UUID.randomUUID(),
            "Order",
            order.getId().toString(),
            "OrderCreated",
            toJsonPayload(order)
        );
        outboxRepo.save(event);
        // Optional optimization: immediately delete outbox row or let scheduled cleanup purge
        return order;
    }

    private String toJsonPayload(Order order) { return "{\"orderId\":" + order.getId() + "}"; }
}

@Service
class IdempotentPaymentConsumer {

    private final ProcessedEventRepository processedRepo;
    private final PaymentService paymentService;

    IdempotentPaymentConsumer(ProcessedEventRepository processedRepo, PaymentService paymentService) {
        this.processedRepo = processedRepo;
        this.paymentService = paymentService;
    }

    @KafkaListener(topics = "events.Order", groupId = "payment-service")
    @Transactional
    public void onOrderCreated(String payload, @Header("id") String eventId) {
        // At-least-once delivery means duplicates WILL happen on rebalance/retry.
        // Deduplicate atomically via UNIQUE primary key on processed_events(event_id).
        int inserted = processedRepo.insertIgnoreDuplicate(UUID.fromString(eventId));
        if (inserted == 0) {
            return; // Already processed — safe no-op
        }
        paymentService.authorizeFromEvent(payload);
    }
}
```

## 8. Common Mistakes & Best Practices
- **Mistake:** Streaming raw internal database tables directly to external consumers without an Outbox or contract layer—coupling every service to internal schema migrations.
- **Mistake:** Omitting a Kafka partition key, which breaks per-entity event ordering (`OrderCreated` arriving after `OrderCancelled`). Always partition by `aggregate_id`.
- **Best practice:** Use **Outbox + Debezium** for guaranteed at-least-once publishing without polling `SELECT * FROM outbox WHERE published = false` (which causes index bloat and lock contention).

## 9. Exercises & Interview Questions
1. **Q:** Why can't Kafka `acks=all` + DB transaction alone provide exactly-once across DB and Kafka?  
   **A:** Because PostgreSQL and Kafka do not share a 2PC coordinator; a network partition after DB commit but before Kafka ack leaves them out of sync.
2. **Q:** What happens if a PostgreSQL Debezium connector crashes for 48 hours on a high-write database?  
   **A:** The inactive replication slot prevents PostgreSQL from recycling WAL segments, eventually filling `pg_wal` disk space and crashing the primary unless `max_slot_wal_keep_size` is configured.
3. **Exercise:** Write the `INSERT INTO processed_events ... ON CONFLICT DO NOTHING` SQL for both PostgreSQL and MySQL (`INSERT IGNORE INTO`).

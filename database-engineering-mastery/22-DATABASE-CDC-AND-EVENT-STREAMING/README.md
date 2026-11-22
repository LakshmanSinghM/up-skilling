# Module 22: Database CDC & Event Streaming with Kafka & Debezium

Welcome to **Module 22: Database CDC & Event Streaming**. This module covers Change Data Capture (CDC) architectures, streaming transaction logs to Apache Kafka, and event-driven data pipelines.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Change Data Capture (CDC) Principles:** Tailing database logs (Postgres WAL, MySQL Binlog) vs. dual writes.
2. **Debezium & Kafka Connect:** Architecture, source connectors, transform filters, schema registry integration.
3. **The Transactional Outbox Pattern:** Solving dual-write inconsistencies atomically within local ACID transactions.
4. **Event Delivery Semantics:** At-least-once delivery, consumer idempotency, event ordering per partition key.
5. **End-to-End Pipelines:** PostgreSQL -> Debezium -> Kafka -> Spring Boot Consumer -> Elasticsearch / Cache Invalidation.

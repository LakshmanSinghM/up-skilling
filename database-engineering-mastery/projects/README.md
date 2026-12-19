# Enterprise Database Engineering Projects Directory

This directory contains specifications, architectural diagrams, entity-relationship models, and implementation runbooks for the 6 end-to-end production projects detailed in [`../27-REAL-WORLD-DATABASE-ARCHITECTURE-CASE-STUDIES/`](../27-REAL-WORLD-DATABASE-ARCHITECTURE-CASE-STUDIES/):

1. `01-ecommerce-platform/` — Monthly partitioned `orders`, atomic `UPDATE inventory ... WHERE available >= :qty`, Redis Cache-Aside, Debezium Outbox.
2. `02-banking-ledger/` — Immutable double-entry `ledger_transactions` + `ledger_entries`, deterministic lock ordering (`min/max`), idempotency key guard.
3. `03-booking-system/` — `event_seats` partial index, `FOR UPDATE SKIP LOCKED` allocator, expiry sweeper, flash-sale concurrency proof.
4. `04-social-media-feed/` — `user_follows` adjacency list, hybrid fan-out (Redis `ZSET` for regular users + read-merge for celebrities).
5. `05-timeseries-analytics/` — ClickHouse `MergeTree` + `AggregatingMergeTree` 1m rollups, PostgreSQL daily range partitions + `BRIN` index.
6. `06-multitenant-saas/` — Shared-schema PostgreSQL Row-Level Security (`CREATE POLICY`), Spring Boot `SET LOCAL` AOP aspect safe for PgBouncer transaction pooling.

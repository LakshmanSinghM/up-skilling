# Engineering Anti-Patterns

## 1. Overview
Common architectural and Java implementation anti-patterns seen in production reviews—and practical fixes.

## 2. Catalog of Anti-Patterns

| Anti-Pattern | Symptom | Why It Hurts | Fix |
|--------------|---------|--------------|-----|
| **God Class / God Service** | `OrderService.java` is 2,500 lines doing pricing, PDF, email, SQL, Stripe | Impossible to test or change safely; merge conflict magnet | Split by cohesive use-case/domain capability |
| **Anemic Domain Model** | Entities are pure getter/setter data bags; all invariants live in giant procedural services | Duplicate validation rules across 5 services; invalid states possible | Enforce invariants inside domain methods (`account.debit(amt)`) |
| **Premature Optimization** | Hand-rolling bit-packing or `Unsafe` hacks before profiling | High bug rate, unreadable code for zero measurable win | Measure first with JMH / `async-profiler`, optimize proven hot paths |
| **Overengineering (Resume-Driven)** | 8 microservices + Kafka + Mongo + GraphQL for a 10 RPS CRUD app | 10x ops complexity, network latency, distributed bugs | Modular Monolith + PostgreSQL + Redis until metrics prove need |
| **Distributed Monolith** | Microservices calling each other synchronously in 6-hop REST chains sharing 1 DB | Worst of both worlds: network latency + tight coupling | Own data per service; communicate via async events (Outbox/Kafka) |
| **Stringly-Typed APIs** | Passing `"ACTIVE"`, `"PENDING"`, JSON strings instead of `enum`/Records | Typos fail at runtime in production instead of compile time | Use Java `enum`, `record`, and sealed hierarchies |
| **Silent Exception Swallowing** | `catch (Exception e) { return null; }` | Hides outages, corrupts downstream state | Handle specifically or wrap + fail loudly with context |

# Module 26: Spring Boot Distributed Databases

Welcome to **Module 26: Spring Boot Distributed Databases**. This module explores advanced Spring Boot 3.x patterns for distributed database interaction.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Dynamic DataSource Routing:** Custom `AbstractRoutingDataSource` implementation dynamically routing read queries to replicas and write queries to primary.
2. **Transaction-Aware Routing:** Inspecting `@Transactional(readOnly = true)` context to bind JDBC connections to replica pools.
3. **Distributed Locking:** Implementing distributed locks with Redis (Redisson) to serialize database transactions across multi-instance microservices.
4. **Idempotency & Resiliency:** Database retry templates, transient connection error recovery, circuit breakers (`Resilience4j`).
5. **Transactional Outbox Implementation:** Complete Spring Boot implementation writing business entity changes and outbox events atomically.

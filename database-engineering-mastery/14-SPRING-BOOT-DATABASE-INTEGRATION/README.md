# Module 14: Spring Boot Database Integration

Welcome to **Module 14: Spring Boot Database Integration**. This module provides production-grade integration patterns between Spring Boot 3.x, Spring Data JPA, Hibernate 6, HikariCP, and PostgreSQL / MySQL.

---

## 📑 Planned Syllabus & Learning Sequence
1. **HikariCP Production Configuration:** Pool sizing formula, timeout tuning, statement caching, leak detection.
2. **JPA & Hibernate Internals:** Persistence context, first-level cache, entity lifecycles (Transient, Managed, Detached, Removed).
3. **Relationship Mapping & Pitfalls:** `@OneToMany`, `@ManyToOne`, avoiding `FetchType.EAGER`, eliminating N+1 queries (`JOIN FETCH`, `@EntityGraph`).
4. **Transaction Management:** `@Transactional` boundaries, propagation levels (`REQUIRED`, `REQUIRES_NEW`), rollback rules, isolation level configuration.
5. **Multi-Datasource Routing:** Read/Write splitting with `AbstractRoutingDataSource`, dynamic read-replica routing based on `@Transactional(readOnly = true)`.
6. **Concurrency in Spring:** Optimistic locking with `@Version`, Pessimistic locking (`LockModeType.PESSIMISTIC_WRITE`).

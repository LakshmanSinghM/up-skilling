# Spring Data JPA Internals

## 1. Overview
Spring Data JPA layers dynamic repository proxies over Hibernate's `EntityManager` (**Persistence Context** / 1st-level cache). Mastering dirty checking, fetch types, `OSIV`, and `JOIN FETCH` / `@EntityGraph` prevents catastrophic N+1 queries and connection exhaustion.

## 2. Why It Matters
Hibernate defaults `@ManyToOne` / `@OneToOne` to `FetchType.EAGER`, and defaults `spring.jpa.open-in-view` (`OSIV`) to `true`. Together, they cause N+1 SQL storms and hold HikariCP connections open while Jackson serializes HTTP JSON!

## 3. Internal Working
- **Persistence Context (1st-Level Cache):** Scoped to the active `@Transactional` session. Holds managed entity snapshots. At `flush`/commit, Hibernate performs **dirty checking** (comparing current field values against initial loaded snapshots) and emits `UPDATE` SQL automatically.
- **N+1 Query Problem:** `SELECT * FROM orders LIMIT 50` (1 query), followed by `50` lazy `SELECT * FROM customers WHERE id = ?` queries when accessing `order.getCustomer()` in a loop.
- **OSIV Trap (`open-in-view=true`):** Binds `EntityManager` + JDBC connection to the entire HTTP request lifecycle so lazy getters work inside Controllers—exhausting DB pools whenever slow clients stream JSON.

## 4. Code Implementation
```java
package com.example.spring;

import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import java.util.*;

public interface OrderJpaRepository extends JpaRepository<OrderEntity, Long> {

    // Eliminates N+1 in a single SQL JOIN
    @Query("SELECT o FROM OrderEntity o JOIN FETCH o.customer WHERE o.status = :status")
    List<OrderEntity> findWithCustomerByStatus(@Param("status") String status);

    // Alternative: declarative @EntityGraph
    @EntityGraph(attributePaths = {"customer", "items"})
    Optional<OrderEntity> findDetailedById(Long id);

    // Read-only DTO projection avoids dirty-checking snapshot memory overhead completely!
    @Query("SELECT new com.example.spring.OrderSummary(o.id, c.email, o.totalCents) FROM OrderEntity o JOIN o.customer c")
    List<OrderSummary> findSummaries();
}

record OrderSummary(Long id, String customerEmail, long totalCents) {}
class OrderEntity {}
```

## 5. Engineering Decisions
- **Always set `spring.jpa.open-in-view: false`** in `application.yml`. Fetch required associations explicitly inside `@Service` via `JOIN FETCH`, `@EntityGraph`, or DTO projections.
- **Always override `@ManyToOne(fetch = FetchType.LAZY)` and `@OneToOne(fetch = FetchType.LAZY)`.**
- **Use `@Transactional(readOnly = true)`** on query methods—skips Hibernate dirty-checking snapshot creation and enables read-replica routing!

## 6. Common Problems
- **`JOIN FETCH` + `Pageable` (`LIMIT`/`OFFSET`):** Fetching a `@OneToMany` collection with `JOIN FETCH` + `Pageable` forces Hibernate to print `HHH90003004: firstResult/maxResults specified with collection fetch; applying in memory`—loading the **entire table into JVM heap**! Fix: paginate IDs first, then `JOIN FETCH` by `WHERE o.id IN :ids`.
- **`@EqualsAndHashCode` (Lombok) on `@Entity`:** Breaks `HashSet` when `@Id` changes from `null` to assigned after `persist()`, and triggers lazy `LazyInitializationException` across relationships.

## 7. Production Perspective
- Enable `spring.jpa.properties.hibernate.jdbc.batch_size: 50` and `order_inserts: true` for bulk writes—and remember **`GenerationType.IDENTITY` disables Hibernate JDBC batching** (use `SEQUENCE` with `allocationSize = 50` on PostgreSQL!).

## 8. Related Topics
- [spring-aop.md](spring-aop.md)
- [Module 02 — Set Internals](../02-collections/set-internals.md)

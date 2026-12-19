# Spring Testing and Testcontainers

## 1. Overview
Fast, trustworthy Spring test suites layer **pure JUnit 5 + Mockito unit tests** (milliseconds, no Spring context) beneath **focused test slices** (`@WebMvcTest`, `@DataJpaTest`) and **real database integration tests** powered by **Testcontainers** (`PostgreSQLContainer`, `@ServiceConnection`).

## 2. Why It Matters
Testing PostgreSQL/MySQL queries against in-memory H2 masks dialect bugs (`JSONB`, `ON CONFLICT`, `SKIP LOCKED`, locking semantics), while booting `@SpringBootTest` with 10 slightly different `@MockBean` combinations blows up Spring TestContext cache memory!

## 3. Internal Working
- **Spring TestContext Caching:** Spring caches the booted `ApplicationContext` keyed by configuration classes, active profiles, and **`@MockitoBean` / `@MockBean` declarations**. Every distinct `@MockBean` set spawns a brand-new Spring context (adding 5–15 seconds + Hikari pools!).
- **Spring Boot 3.1+ `@ServiceConnection`:** Automatically configures `spring.datasource.*` / Redis / Kafka properties directly from a Testcontainers `@Container` bean—eliminating `@DynamicPropertySource` boilerplate!

## 4. Code Implementation
```java
package com.example.spring;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

@SpringBootTest
@Testcontainers
class OrderRepositoryIntegrationTest {

    // Shared static container keeps startup fast across test methods
    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine");

    @Test
    void contextLoadsAgainstRealPostgres() {
        // Run actual SQL, Flyway migrations, and Hibernate queries against PostgreSQL 16
    }
}
```

## 5. Engineering Decisions
- **80% Pure JUnit 5 + Mockito unit tests** for domain/service logic (no Spring startup!).
- **Use `@WebMvcTest(MyController.class)`** for validation/HTTP serialization/security status codes.
- **Use `@DataJpaTest` + Testcontainers** (with `@AutoConfigureTestDatabase(replace = NONE)`) for complex SQL/JPQL queries and Flyway verification.
- **Put `@Container static` Testcontainers in a single shared `AbstractIntegrationTest` base class** so Spring reuses **one** `ApplicationContext` and **one** PostgreSQL container across all integration test classes!

## 6. Common Problems
- Using H2 in PostgreSQL compatibility mode (`MODE=PostgreSQL`) instead of Testcontainers—breaks on native PostgreSQL syntax and hides index/transaction differences.
- Leaving `@SpringBootTest` dirtying context (`@DirtiesContext`) or using `@MockBean` inconsistently—causes OOM or 10-minute CI test suites.

## 7. Production Perspective
- On 8 GB RAM dev laptops, keep Testcontainers lightweight (`postgres:16-alpine`, `redis:7.2-alpine`) and reuse one singleton container per test suite (`withReuse(true)` in `~/.testcontainers.properties` locally).

## 8. Related Topics
- [spring-data-jpa-internals.md](spring-data-jpa-internals.md)
- [spring-core-internals.md](spring-core-internals.md)

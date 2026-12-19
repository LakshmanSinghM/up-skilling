# Module 09 — Spring Integration

How Spring Boot and Hibernate leverage core Java mechanics: IoC container & bean lifecycle, CGLIB/JDK proxies, JPA persistence context & N+1 traps, `@Async` & transactional events, Spring Security filter chain, and Testcontainers testing.

---

## Contents

| File | Concept |
|------|---------|
| [spring-core-internals.md](spring-core-internals.md) | `ApplicationContext`, bean lifecycle, scopes, constructor injection |
| [spring-aop.md](spring-aop.md) | JDK dynamic vs CGLIB proxies, `@Transactional` self-invocation trap |
| [spring-data-jpa-internals.md](spring-data-jpa-internals.md) | `EntityManager`, 1st-level cache, OSIV, N+1 (`JOIN FETCH`, `@EntityGraph`) |
| [spring-async-and-events.md](spring-async-and-events.md) | `@Async` pools, `TaskDecorator`, `@TransactionalEventListener`, virtual threads |
| [spring-security-internals.md](spring-security-internals.md) | `SecurityFilterChain`, `SecurityContextHolder`, JWT stateless filters |
| [spring-testing.md](spring-testing.md) | Test slices (`@WebMvcTest`, `@DataJpaTest`), `MockMvc`, Testcontainers context caching |

---

## Prerequisites

- [Module 01 — Reflection and Annotations](../01-core-java/reflection-and-annotations.md)
- [Module 04 — Concurrency](../04-concurrency/README.md)

## What Comes Next

- [Module 10 — Engineering Patterns](../10-engineering-patterns/README.md)

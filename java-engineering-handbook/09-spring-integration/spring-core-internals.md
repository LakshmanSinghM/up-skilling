# Spring Core Internals

## 1. Overview
Spring's IoC container (`ApplicationContext`) instantiates, wires, decorates (via `BeanPostProcessor` proxies), and manages singleton beans through a deterministic lifecycle—distinct from plain Java `new` instantiation.

## 2. Why It Matters
Understanding `BeanPostProcessor` ordering, constructor injection vs field injection, and bean scopes explains circular dependency failures, why fields are `null` inside constructors when using `@Autowired` field injection, and why Spring Boot 2.6+ bans circular dependencies by default.

## 3. Internal Working
### Bean Lifecycle Sequence
1. Scan & register `BeanDefinition` metadata (`BeanFactoryPostProcessor`, e.g., `@ConfigurationProperties` binding).
2. Instantiate bean via constructor (Java reflection `Constructor.newInstance()`).
3. Populate properties / dependencies.
4. `BeanPostProcessor.postProcessBeforeInitialization` -> `@PostConstruct` / `InitializingBean.afterPropertiesSet()` -> `BeanPostProcessor.postProcessAfterInitialization` (**this is where `@Transactional`, `@Async`, `@Cacheable` proxies are wrapped!**).
5. Ready in singleton cache (`ConcurrentHashMap` inside `DefaultSingletonBeanRegistry`) until `@PreDestroy` on shutdown.

## 4. Code Implementation
```java
package com.example.spring;

import jakarta.annotation.PostConstruct;
import org.springframework.stereotype.Service;

@Service
public class OrderNotificationService {
    private final EmailClient emailClient;

    // Constructor injection (single constructor -> @Autowired optional since Spring 4.3):
    // Guarantees immutability (final fields) and pure unit testability without Spring!
    public OrderNotificationService(EmailClient emailClient) {
        this.emailClient = emailClient;
    }

    @PostConstruct
    void init() {
        // Safe to read injected dependencies here (unlike inside constructor with field injection)
    }

    public interface EmailClient { void send(String msg); }
}
```

## 5. Engineering Decisions
- **Always use constructor injection** (`private final` dependencies). Never use `@Autowired` field injection—it hides coupling, breaks `final` JMM safe publication, and forces reflection in unit tests.
- **Keep singleton beans stateless** (no mutable instance fields—multiple HTTP threads execute concurrently on the exact same singleton instance!).

## 6. Common Problems
- **Injecting a `prototype` bean into a `singleton` bean:** The prototype is injected *once* at startup, behaving effectively like a singleton! Inject `ObjectProvider<PrototypeBean>` and call `.getObject()` when a fresh instance is truly needed per call.
- **Circular dependencies (`A -> B -> A`):** Indicates blurred responsibility—extract a shared third service or publish an `ApplicationEvent`.

## 7. Production Perspective
- `@Configuration(proxyBeanMethods = false)` ("lite mode") skips CGLIB subclass generation for `@Configuration` classes when `@Bean` methods don't invoke sibling `@Bean` methods directly—speeding up Spring Boot startup.

## 8. Related Topics
- [spring-aop.md](spring-aop.md)
- [Module 01 — Reflection and Annotations](../01-core-java/reflection-and-annotations.md)

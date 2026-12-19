# Logging Best Practices

## 1. Overview
Production logging uses **SLF4J** as the facade over **Logback** (or Log4j2) emitting structured JSON logs enriched with **MDC** (`traceId`, `requestId`, `userId`)—never synchronous `System.out.println` or eager string concatenation.

## 2. Why It Matters
Unstructured multi-line logs break log aggregators (Loki, ELK, CloudWatch). Eager string concatenation allocates garbage even when `DEBUG` is disabled. Blocking synchronous disk/console appenders stall request threads under traffic bursts.

## 3. Internal Working
- **Parameterized SLF4J (`log.debug("Order {} failed for user {}", orderId, userId)`):** Skips string formatting completely if `DEBUG` is disabled.
- **MDC (`Mapped Diagnostic Context`):** Stores key-value pairs in an internal `ThreadLocal<Map<String, String>>`. **Warning:** MDC is thread-bound—you must propagate and clear MDC across `ExecutorService` / `@Async` boundaries using `TaskDecorator` or `try/finally { MDC.clear(); }`.

## 4. Code Implementation
```java
package com.example.production;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;

public class StructuredLoggingDemo {
    private static final Logger log = LoggerFactory.getLogger(StructuredLoggingDemo.class);

    public void processOrder(String requestId, String orderId, long amountCents) {
        MDC.put("requestId", requestId);
        try {
            log.info("Order processed orderId={} amountCents={}", orderId, amountCents);
        } catch (RuntimeException ex) {
            // Pass exception as the LAST argument — SLF4J prints stack trace cleanly
            log.error("Order failed orderId={}", orderId, ex);
            throw ex;
        } finally {
            MDC.clear(); // mandatory on pooled threads!
        }
    }
}
```

## 5. Engineering Decisions
- **Use structured JSON logs** (`logstash-logback-encoder` or Spring Boot 3.4+ `logging.structured.format.console=logstash`) in containers so Loki/ELK can index `orderId` and `traceId` without fragile regex parsing.
- **Never log PII, JWTs, passwords, or credit card numbers.**

## 6. Common Problems
- **Logging and rethrowing at every layer:** Creates 4 identical 80-line stack traces per failure. Log once at the boundary (`@RestControllerAdvice` or consumer handler).
- **Forgetting `MDC.clear()`:** Leaks `requestId` onto subsequent unrelated requests handled by the same Tomcat thread.

## 7. Production Perspective
- Use Logback `AsyncAppender` (with `neverBlock=true` for non-audit logs) or Log4j2 LMAX Disruptor async loggers so slow stdout pipes never stall API workers.

## 8. Related Topics
- [metrics-and-tracing.md](metrics-and-tracing.md)
- [Module 04 — Concurrency Patterns](../04-concurrency/concurrency-patterns.md)

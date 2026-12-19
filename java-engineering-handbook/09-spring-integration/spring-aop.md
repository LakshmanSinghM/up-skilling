# Spring AOP and Proxies

## 1. Overview
Spring AOP implements cross-cutting concerns (`@Transactional`, `@Async`, `@Cacheable`, `@Retryable`, `@PreAuthorize`) by wrapping target beans in **runtime proxies** (JDK Dynamic Proxy or CGLIB/ByteBuddy subclass proxy).

## 2. Why It Matters
Every Spring developer hits the **self-invocation trap** (`this.saveInternal()`) where `@Transactional` or `@Async` silently does nothing because calls inside `this` bypass the Spring proxy!

## 3. Internal Working
- **JDK Dynamic Proxy:** Generates a class implementing the target's interfaces via `java.lang.reflect.Proxy` + `InvocationHandler`.
- **CGLIB Proxy (Spring Boot default `proxyTargetClass=true`):** Dynamically generates a **subclass** (`OrderService$$SpringCGLIB$$0 extends OrderService`) overriding non-`final` public/package-private methods to run `MethodInterceptor` advice (open DB transaction -> call `super.method()` -> commit/rollback).

```text
Caller ---> [ OrderService$$CGLIB Proxy ] ---> Begin TX ---> [ Real OrderService ]
                    ^
                    |   (Bypassed when OrderService calls `this.innerMethod()`!)
```

## 4. Code Implementation
```java
package com.example.spring;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class BillingService {

    private final BillingWorker worker;

    public BillingService(BillingWorker worker) {
        this.worker = worker;
    }

    public void processBatch() {
        // BAD: this.chargeSingle() bypasses the proxy -> @Transactional is IGNORED!
        // GOOD: delegate to another Spring bean so call goes through BillingWorker's CGLIB proxy
        worker.chargeSingle();
    }

    @Service
    public static class BillingWorker {
        @Transactional
        public void chargeSingle() {
            // Proxy opens & commits transaction properly!
        }
    }
}
```

## 5. Engineering Decisions
- **Never put `@Transactional` on `private` or `final` methods (or `final` classes):** CGLIB cannot override `private`/`final` methods, silently ignoring the annotation!
- **Do not use `@Transactional` on controllers:** Keep transaction boundaries in the `@Service` layer, wrapping only database work (not external HTTP calls).

## 6. Common Problems
- **Self-invocation ignoring `@Transactional(propagation = REQUIRES_NEW)` or `@Async`.** Fix by extracting to a separate bean (cleanest) or injecting `TransactionTemplate` programmatically!
- **Putting `@Transactional` on checked exceptions without `rollbackFor`:** By default, Spring only rolls back on `RuntimeException` and `Error`—checked exceptions (`IOException`) **commit** the transaction unless `@Transactional(rollbackFor = Exception.class)` is set!

## 7. Production Perspective
- Prefer `TransactionTemplate` when you need fine-grained transaction scope around a short DB block inside a longer HTTP/Redis workflow, avoiding accidental long-held DB connections.

## 8. Related Topics
- [spring-core-internals.md](spring-core-internals.md)
- [spring-data-jpa-internals.md](spring-data-jpa-internals.md)

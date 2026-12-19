# Spring Async, Events, and Virtual Threads

## 1. Overview
Spring supports decoupled background execution via **`@Async`**, domain events via **`ApplicationEventPublisher`** / **`@TransactionalEventListener`**, and seamless **Java 21 Virtual Threads** via `spring.threads.virtual.enabled=true`.

## 2. Why It Matters
By default, `@Async` uses `SimpleAsyncTaskExecutor`, which spawns an **unbounded new platform thread on every single call** (unless virtual threads are enabled or a custom `TaskExecutor` bean is defined). And publishing Kafka/email events inside `@Transactional` via plain `@EventListener` fires even if the DB commit later rolls back!

## 3. Internal Working
- **`@TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)`:** Registers a `TransactionSynchronization` hook—executing the listener **only after** PostgreSQL/MySQL commits cleanly! (Note: inside `AFTER_COMMIT`, the original transaction is already closed, so opening a new DB write requires `REQUIRES_NEW` or an async outbox worker.)
- **Spring Boot 3.2+ Virtual Threads:** `spring.threads.virtual.enabled=true` switches Tomcat's request pool and Spring's default `applicationTaskExecutor` (`@Async`) to `VirtualThreadTaskExecutor` automatically.

## 4. Code Implementation
```java
package com.example.spring;

import org.slf4j.MDC;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.annotation.*;
import org.springframework.core.task.TaskDecorator;
import org.springframework.scheduling.annotation.*;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.event.*;

import java.util.Map;
import java.util.concurrent.Executor;

@Configuration
@EnableAsync
class AsyncConfig implements AsyncConfigurer {
    @Override
    @Bean("appAsyncExecutor")
    public Executor getAsyncExecutor() {
        ThreadPoolTaskExecutor exec = new ThreadPoolTaskExecutor();
        exec.setCorePoolSize(4);
        exec.setMaxPoolSize(16);
        exec.setQueueCapacity(200);
        exec.setThreadNamePrefix("async-");
        exec.setWaitForTasksToCompleteOnShutdown(true);
        exec.setAwaitTerminationSeconds(30);
        exec.setTaskDecorator(mdcPropagatingDecorator());
        exec.initialize();
        return exec;
    }

    private TaskDecorator mdcPropagatingDecorator() {
        return runnable -> {
            Map<String, String> callerMdc = MDC.getCopyOfContextMap();
            return () -> {
                try {
                    if (callerMdc != null) MDC.setContextMap(callerMdc);
                    runnable.run();
                } finally {
                    MDC.clear();
                }
            };
        };
    }
}

@Service
class OrderEventFlow {
    record OrderPlacedEvent(Long orderId) {}
    private final ApplicationEventPublisher publisher;

    OrderEventFlow(ApplicationEventPublisher publisher) { this.publisher = publisher; }

    @Transactional
    public void placeOrder(Long orderId) {
        // DB save here...
        publisher.publishEvent(new OrderPlacedEvent(orderId));
    }

    @Async("appAsyncExecutor")
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT)
    public void onOrderCommitted(OrderPlacedEvent event) {
        System.out.println("Notify customer after commit for order: " + event.orderId());
    }
}
```

## 5. Engineering Decisions
- **Always configure an explicit bounded `TaskExecutor`** (`@EnableAsync`) and `TaskDecorator` for MDC/tracing propagation.
- **For guaranteed delivery across crashes, prefer the Transactional Outbox + Debezium CDC** over in-memory `@Async` + `@TransactionalEventListener(AFTER_COMMIT)` (since a JVM crash right after DB commit loses in-memory async events).

## 6. Common Problems
- `@Async void` methods swallow uncaught exceptions unless `AsyncUncaughtExceptionHandler` is registered! Return `CompletableFuture<T>` when callers need errors or results.
- Calling an `@Async` method on `this` bypasses the proxy and runs synchronously.

## 7. Production Perspective
- On Java 21 + Spring Boot 3.2+, enabling `spring.threads.virtual.enabled=true` lets blocking I/O `@Async` tasks scale effortlessly—still guard downstream DB/HTTP clients with bounded pools or `Semaphore`s.

## 8. Related Topics
- [spring-aop.md](spring-aop.md)
- [Module 04 — Virtual Threads](../04-concurrency/virtual-threads.md)

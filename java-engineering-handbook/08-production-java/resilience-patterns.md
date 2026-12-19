# Resilience Patterns (Timeouts, Retries, Circuit Breakers, Bulkheads)

## 1. Overview
Every external network call (HTTP, Redis, PostgreSQL, Kafka) must enforce **bounded timeouts**, selective **retries with exponential backoff + jitter**, **circuit breakers**, and **bulkheads** so one slow dependency cannot cascade into a full-system outage.

## 2. Why It Matters
A downstream service hanging indefinitely without a read timeout consumes every Tomcat/executor thread in seconds—turning a partial dependency hiccup into total service unavailability.

## 3. Internal Working
- **Timeouts:** Always set *both* **connect timeout** (TCP handshake, e.g. 500ms–2s) and **read/socket timeout** (response budget, e.g. 2s–5s).
- **Exponential Backoff + Jitter:** `delay = min(maxDelay, base * 2^attempt) * random(0.5, 1.0)`. Jitter prevents synchronized "thundering herd" retry waves when a dependency recovers.
- **Circuit Breaker (`Resilience4j`):** State machine (`CLOSED` -> `OPEN` once failure/slow-call rate exceeds threshold -> `HALF_OPEN` probe calls after wait duration).
- **Bulkhead:** Caps concurrent in-flight calls (via `Semaphore` or isolated `ThreadPool`) per downstream client so one slow partner cannot starve healthy endpoints.

## 4. Code Implementation
```java
package com.example.production;

import io.github.resilience4j.circuitbreaker.CircuitBreaker;
import io.github.resilience4j.circuitbreaker.CircuitBreakerConfig;
import io.github.resilience4j.retry.Retry;
import io.github.resilience4j.retry.RetryConfig;

import java.time.Duration;
import java.util.function.Supplier;

public class ResilienceDemo {
    public static void main(String[] args) {
        CircuitBreaker cb = CircuitBreaker.of("inventoryApi", CircuitBreakerConfig.custom()
                .failureRateThreshold(50)
                .slidingWindowSize(20)
                .waitDurationInOpenState(Duration.ofSeconds(15))
                .build());

        Retry retry = Retry.of("inventoryRetry", RetryConfig.custom()
                .maxAttempts(3)
                .waitDuration(Duration.ofMillis(100))
                .retryExceptions(java.io.IOException.class) // ONLY transient idempotent failures!
                .build());

        Supplier<String> call = CircuitBreaker.decorateSupplier(cb,
                Retry.decorateSupplier(retry, () -> "OK"));
        System.out.println(call.get());
    }
}
```

## 5. Engineering Decisions
- **Retry ONLY idempotent operations** (`GET`, or `POST` carrying an `Idempotency-Key` header)—never blindly retry non-idempotent payment charges on read timeouts!
- **Timeout < Caller Timeout:** Ensure downstream timeout budgets shrink along the call chain, and retry budgets fit inside your HTTP endpoint SLA.

## 6. Common Problems
- **Blindly wrapping `Retry` outside `CircuitBreaker` vs inside:** Putting `Retry` *inside* `CircuitBreaker` counts every failed attempt toward tripping the breaker; putting `CircuitBreaker` *inside* `Retry` lets `Retry` abort immediately once the circuit opens (`CallNotPermittedException`)—almost always put `CircuitBreaker` inside `Retry` (Resilience4j's default Spring order)!
- **Default `RestTemplate` / `WebClient` with infinite timeouts:** Always explicitly configure client HTTP timeouts.

## 7. Production Perspective
- Expose Resilience4j state (`resilience4j_circuitbreaker_state`) to Prometheus and alert when critical circuit breakers flip to `OPEN`.

## 8. Related Topics
- [shutdown-and-lifecycle.md](shutdown-and-lifecycle.md)
- [metrics-and-tracing.md](metrics-and-tracing.md)

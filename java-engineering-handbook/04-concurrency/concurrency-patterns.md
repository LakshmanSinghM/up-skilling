# Concurrency Patterns

## 1. Overview

Beyond low-level locks, `java.util.concurrent` offers high-level coordination primitives (`Semaphore`, `CountDownLatch`, `CyclicBarrier`, `Phaser`) and thread-confinement tools (`ThreadLocal`) that solve common backend coordination problems cleanly.

---

## 2. Why It Matters

Choosing the right synchronizer avoids brittle `wait()`/`notifyAll()` code, and understanding `ThreadLocal` lifecycle inside pooled threads prevents catastrophic cross-request security leaks (e.g., User A seeing User B's JWT/tenant context!).

---

## 3. Internal Working

| Utility | Purpose | Reusable? | Notes |
|---------|---------|-----------|-------|
| **`Semaphore`** | Limits concurrent access to `N` permits | Yes (`release()`) | Ideal for rate-limiting / bulkheads (especially with Virtual Threads!) |
| **`CountDownLatch`** | One or more threads wait until `N` events finish | **No** (one-shot) | Great for startup readiness or fan-out join |
| **`CyclicBarrier`** | `N` threads wait for each other at a barrier point | **Yes** (resets) | Optional barrier action when all arrive |
| **`ThreadLocal<T>`** | Per-thread storage stored inside `Thread.threadLocals` (`ThreadLocalMap`) | Per thread | **WeakReference keys, StrongReference values!** |

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.util.concurrent.*;

public class ConcurrencyPatternsDemo {

    // 1. Semaphore Bulkhead (caps concurrent calls to a rate-limited external API)
    private final Semaphore apiPermits = new Semaphore(5);

    public String callExternalApi() throws InterruptedException {
        apiPermits.acquire();
        try {
            return "API response";
        } finally {
            apiPermits.release();
        }
    }

    // 2. ThreadLocal Context Holder — ALWAYS call clear() in finally!
    static final class RequestContext {
        private static final ThreadLocal<String> TENANT = new ThreadLocal<>();

        static void setTenant(String id) { TENANT.set(id); }
        static String getTenant()        { return TENANT.get(); }
        static void clear()              { TENANT.remove(); } // Prevents memory & security leaks!
    }

    // 3. CountDownLatch coordinating parallel workers
    public static void main(String[] args) throws InterruptedException {
        CountDownLatch latch = new CountDownLatch(3);
        try (ExecutorService pool = Executors.newFixedThreadPool(3)) {
            for (int i = 1; i <= 3; i++) {
                int workerId = i;
                pool.submit(() -> {
                    try {
                        System.out.println("Worker " + workerId + " initialized");
                    } finally {
                        latch.countDown(); // ALWAYS in finally so main thread never hangs!
                    }
                });
            }
            boolean done = latch.await(5, TimeUnit.SECONDS);
            System.out.println("All ready: " + done);
        }
    }
}
```

---

## 5. Engineering Decisions

- **Use `Semaphore` instead of a fixed thread pool** to cap concurrent downstream calls when running on Virtual Threads.
- **Prefer `ScopedValue` (Java 24 final)** over `ThreadLocal` for passing request/security context on virtual threads.

---

## 6. Common Problems

- **`ThreadLocal` Memory & Security Leak in Tomcat:** Tomcat reuses worker threads across HTTP requests. Failing to call `threadLocal.remove()` in a `finally` block (e.g., servlet `Filter`) leaks both memory (the `ThreadLocalMap` value stays strongly referenced forever while the thread lives!) and leaks Tenant/User A's data to Request B!
- **`CountDownLatch.countDown()` missing from `finally`:** If a worker throws an exception before `countDown()`, the awaiting thread hangs forever unless `await(timeout)` is used.

---

## 7. Production Perspective

- Spring Security's `SecurityContextHolder`, SLF4J's `MDC` (Mapped Diagnostic Context), and Spring's `TransactionSynchronizationManager` all rely on `ThreadLocal` cleaned up automatically via framework servlet filters / AOP `finally` blocks.

---

## 8. Related Topics

- [locks-and-conditions.md](locks-and-conditions.md)
- [virtual-threads.md](virtual-threads.md)
- [Module 09 — Spring Security Internals](../09-spring-integration/spring-security-internals.md)

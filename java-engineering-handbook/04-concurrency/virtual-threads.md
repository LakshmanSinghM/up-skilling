# Virtual Threads (Java 21+)

## 1. Overview

Virtual threads (finalized in Java 21, JEP 444) are lightweight JVM-managed threads scheduled onto a small `ForkJoinPool` of OS **carrier threads**. They scale to hundreds of thousands of concurrent blocking I/O operations while keeping simple synchronous, stack-trace-friendly Java code.

---

## 2. Why It Matters

Traditional platform threads tie 1 Java thread to 1 OS thread (~1 MB stack, expensive kernel context switches), capping servers at a few thousand concurrent blocking requests. Virtual threads allow blocking JDBC/HTTP code to match reactive WebFlux throughput without callback/Mono complexity.

---

## 3. Internal Working

- **Mounting / Unmounting:** When a virtual thread executes a blocking JDK I/O operation (`Socket`, `LockSupport.park`, `BlockingQueue.take`, `Thread.sleep`), the JVM copies its compact stack frames (**continuation** chunk) off the carrier OS thread onto the Java heap and **unmounts**, freeing the carrier thread immediately for another virtual thread! When I/O completes, the virtual thread is re-queued to resume on an available carrier.
- **Pinning (Java 21 vs Java 24):**
  - On **Java 21–23**, if a virtual thread blocks while inside a **`synchronized` block/method** or a JNI native frame, it **cannot unmount** (it "pins" the OS carrier thread). Replace `synchronized` around I/O with `ReentrantLock` on Java 21!
  - **Java 24 (JEP 491)** resolves `synchronized` pinning completely—virtual threads can unmount inside `synchronized` monitors.
- **Structured Concurrency & Scoped Values:** Preview in Java 21, finalized in Java 24 (`StructuredTaskScope`, `ScopedValue`) to manage fan-out task lifetimes and immutable context propagation cleanly without `ThreadLocal` memory overhead.

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.time.Duration;
import java.util.concurrent.*;

// Requires Java 21+
public class VirtualThreadsDemo {
    public static void main(String[] args) throws Exception {
        // 1. Direct virtual thread creation
        Thread vt = Thread.ofVirtual().name("vt-worker").start(() -> {
            System.out.println("Is virtual: " + Thread.currentThread().isVirtual());
        });
        vt.join();

        // 2. Per-task executor (NEVER pool virtual threads!)
        try (ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor()) {
            Future<String> user = executor.submit(() -> {
                Thread.sleep(Duration.ofMillis(100)); // unmounts carrier — zero OS thread blocked!
                return "User-42";
            });
            Future<String> order = executor.submit(() -> {
                Thread.sleep(Duration.ofMillis(100));
                return "Order-99";
            });
            System.out.println(user.get() + " -> " + order.get());
        }
    }
}
```

---

## 5. Engineering Decisions

- **Use Virtual Threads for:** High-concurrency **I/O-bound** microservices (REST/gRPC handlers calling PostgreSQL, Redis, HTTP APIs).
- **Do NOT use Virtual Threads for:**
  - **CPU-bound computation** (cryptography, video encoding)—virtual threads don't create extra CPU cores!
  - **Pooling:** Never wrap virtual threads in a fixed pool (`newFixedThreadPool`); create a fresh virtual thread per task (`newVirtualThreadPerTaskExecutor`), and throttle concurrency using a **`Semaphore`** instead of a thread pool!

---

## 6. Common Problems

- **Thread-per-task vs Database Connection Pool exhaustion:** Spawning 10,000 virtual threads hitting HikariCP (`maximum-pool-size: 20`) just queues 9,980 virtual threads waiting on HikariCP (or causes timeout exceptions). Use a `Semaphore` if limiting concurrency against downstream resources.
- **Caching heavy objects in `ThreadLocal`:** With 500 platform threads, 500 `SimpleDateFormat`/byte buffers is fine; with 200,000 virtual threads, `ThreadLocal` causes OOM! Migrate to `ScopedValue` (Java 24 final) or shared thread-safe instances.
- **Pinning on Java 21:** Detect pinning in production with `-Djdk.tracePinnedThreads=short` or JFR `jdk.VirtualThreadPinned` event.

---

## 7. Production Perspective

- In Spring Boot 3.2+ on Java 21+, enable `spring.threads.virtual.enabled=true` in `application.yml` to automatically switch Tomcat/Jetty request handling and `@Async` tasks to virtual threads.
- Verify JDBC driver compatibility: PostgreSQL `pgjdbc` 42.7+ and MySQL Connector/J 9.0+ have removed internal `synchronized` bottlenecks around socket reads to avoid Java 21 pinning.

---

## 8. Related Topics

- [executors-and-threadpool.md](executors-and-threadpool.md)
- [Module 09 — Spring Async and Events](../09-spring-integration/spring-async-and-events.md)

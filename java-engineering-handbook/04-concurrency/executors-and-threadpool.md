# Executors and ThreadPoolExecutor

## 1. Overview

`ThreadPoolExecutor` decouples task submission from thread execution using a core pool, a work queue, a max pool, and a `RejectedExecutionHandler`. Proper pool sizing, bounded queues, and graceful shutdown prevent OOM crashes and thread starvation in production servers.

---

## 2. Why It Matters

`Executors.newFixedThreadPool()` uses an **unbounded** `LinkedBlockingQueue` (capacity `Integer.MAX_VALUE`), causing silent `OutOfMemoryError` under slow downstream calls. `Executors.newCachedThreadPool()` spawns **unbounded** threads (`Integer.MAX_VALUE`), crashing the OS under traffic bursts.

---

## 3. Internal Working

### `ThreadPoolExecutor` Task Submission Order (Common Misconception!)
When `executor.execute(task)` runs:
1. If active threads `< corePoolSize` -> spawn a new core thread immediately (even if idle threads exist).
2. Else if `workQueue.offer(task)` succeeds -> **enqueue the task** (does NOT grow beyond `corePoolSize` yet!).
3. Else (queue is FULL!) and active threads `< maximumPoolSize` -> spawn a new non-core thread.
4. Else (queue FULL and pool at `maximumPoolSize`) -> invoke `RejectedExecutionHandler` (`AbortPolicy`, `CallerRunsPolicy`, `DiscardPolicy`, `DiscardOldestPolicy`).

> **Critical Insight:** If you pass an unbounded queue (`new LinkedBlockingQueue<>()`), `maximumPoolSize` is **completely ignored** because step 2 never fails!

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicInteger;

public class ThreadPoolDemo {

    public static ThreadPoolExecutor createBoundedPool(String namePrefix, int core, int max, int queueCap) {
        AtomicInteger seq = new AtomicInteger(1);
        ThreadFactory factory = r -> {
            Thread t = new Thread(r, namePrefix + "-" + seq.getAndIncrement());
            t.setDaemon(false);
            return t;
        };

        return new ThreadPoolExecutor(
            core, max,
            60L, TimeUnit.SECONDS,
            new ArrayBlockingQueue<>(queueCap), // ALWAYS bound the queue!
            factory,
            new ThreadPoolExecutor.CallerRunsPolicy() // Natural backpressure when saturated
        );
    }

    public static void shutdownGracefully(ExecutorService pool) {
        pool.shutdown(); // Stop accepting new tasks, finish queued ones
        try {
            if (!pool.awaitTermination(30, TimeUnit.SECONDS)) {
                pool.shutdownNow(); // Interrupt running tasks
                if (!pool.awaitTermination(10, TimeUnit.SECONDS)) {
                    System.err.println("Pool did not terminate cleanly");
                }
            }
        } catch (InterruptedException e) {
            pool.shutdownNow();
            Thread.currentThread().interrupt();
        }
    }
}
```

---

## 5. Engineering Decisions

- **Pool Sizing Formulas (for platform threads):**
  - **CPU-bound tasks:** `cores` or `cores + 1` (more threads just add context-switching overhead).
  - **I/O-bound tasks:** `cores * (1 + waitTime / computeTime)` — or on Java 21+, use `Executors.newVirtualThreadPerTaskExecutor()` and avoid platform thread pool math!
- **Rejection Policies:**
  - `AbortPolicy` (default): Throws `RejectedExecutionException`—good for fast-fail REST endpoints returning HTTP 503.
  - `CallerRunsPolicy`: Runs the task on the submitting thread, throttling intake naturally (backpressure)—beware using it on an event-loop thread like Netty!

---

## 6. Common Problems

- **Submitting parent + child tasks to the same bounded pool (Thread Pool Starvation):** Parent tasks block waiting for `childFuture.get()`, while all queue slots wait for parent threads to free -> **deadlock**. Always use separate pools or non-blocking composition.
- **Swallowed exceptions on `executor.execute()` vs `executor.submit()`:** `submit()` captures exceptions inside the returned `Future`—if you never call `future.get()`, exceptions vanish silently!

---

## 7. Production Perspective

- In Spring Boot, customize `ThreadPoolTaskExecutor` for `@Async` with explicit queue capacity, thread name prefix, and `setWaitForTasksToCompleteOnShutdown(true)` + `setAwaitTerminationSeconds(30)`.
- Monitor `pool.getQueue().size()`, `pool.getActiveCount()`, and rejected count via Micrometer (`ExecutorServiceMetrics`).

---

## 8. Related Topics

- [future-and-completable-future.md](future-and-completable-future.md)
- [virtual-threads.md](virtual-threads.md)
- [Module 08 — Shutdown and Lifecycle](../08-production-java/shutdown-and-lifecycle.md)

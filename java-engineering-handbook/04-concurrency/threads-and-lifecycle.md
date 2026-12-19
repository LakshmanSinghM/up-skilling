# Threads and Lifecycle

## 1. Overview

A platform `Thread` wraps an OS kernel thread (1:1 mapping, ~1 MB stack). Threads transition through six states defined in `Thread.State`. Java uses **cooperative interruption**—not forced termination—to cancel running threads safely.

---

## 2. Why It Matters

Swallowing `InterruptedException` silently breaks graceful server shutdowns (`SIGTERM`), timeouts, and task cancellation. Creating unmanaged raw `new Thread()` per request exhausts OS memory (`OutOfMemoryError: unable to create native thread`).

---

## 3. Internal Working

### `Thread.State` Transitions
```text
NEW --start()--> RUNNABLE <--> TIMED_WAITING (sleep / wait(ms) / join(ms))
                    ^  ^
                    |  +-----> WAITING (wait() / join() / LockSupport.park())
                    +--------> BLOCKED (waiting to acquire synchronized monitor)
                    +--------> TERMINATED (run() finishes or throws uncaught exception)
```
Note: `RUNNABLE` covers both "currently executing on CPU" and "ready in OS run queue waiting for CPU slice".

### Cooperative Interruption
`thread.interrupt()` sets a boolean interrupt flag on the target thread (and wakes it up with `InterruptedException` if blocked in `sleep`, `wait`, `join`, or `BlockingQueue.take`). Notice: catching `InterruptedException` **clears** the interrupt flag!

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.time.Duration;

public class ThreadLifecycleDemo {
    public static void main(String[] args) throws InterruptedException {
        Thread worker = new Thread(() -> {
            while (!Thread.currentThread().isInterrupted()) {
                try {
                    // Simulate polling work
                    Thread.sleep(Duration.ofMillis(200));
                } catch (InterruptedException e) {
                    // Catching InterruptedException CLEARS the flag -> restore it!
                    Thread.currentThread().interrupt();
                    System.out.println("Worker interrupted cleanly, exiting.");
                    break;
                }
            }
        }, "order-poller");

        // UncaughtExceptionHandler prevents silent thread death
        worker.setUncaughtExceptionHandler((t, ex) ->
            System.err.println("Thread " + t.getName() + " crashed: " + ex.getMessage())
        );

        worker.start();
        Thread.sleep(500);
        worker.interrupt();
        worker.join(); // wait for TERMINATED
    }
}
```

---

## 5. Engineering Decisions

- **Always prefer `ExecutorService` / `CompletableFuture` / Virtual Threads** over manually calling `new Thread(...).start()`.
- **Daemon vs Non-Daemon:** JVM exits immediately once all non-daemon threads finish (`daemon` threads are killed mid-execution without running `finally`). Never run persistence/flush jobs on daemon threads without a shutdown hook.

---

## 6. Common Problems

- **Calling `thread.run()` instead of `thread.start()`:** Executes synchronously on the *caller* thread without spawning a new thread.
- **Swallowing `InterruptedException`:** `catch (InterruptedException e) {}` discards the cancellation signal. Either rethrow or call `Thread.currentThread().interrupt()`.
- **Calling `Thread.stop()`:** Deprecated since Java 1.2 and removed/broken in modern Java—leaves shared invariants half-updated.

---

## 7. Production Perspective

- Always name threads meaningfully (`Thread.ofPlatform().name("kafka-worker-", 0)` or `ThreadFactory`) so thread dumps (`jstack`) immediately pinpoint which subsystem is stuck.

---

## 8. Related Topics

- [executors-and-threadpool.md](executors-and-threadpool.md)
- [virtual-threads.md](virtual-threads.md)

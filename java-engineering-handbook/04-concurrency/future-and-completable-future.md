# Future and CompletableFuture

## 1. Overview

`CompletableFuture<T>` implements both `Future<T>` and `CompletionStage<T>`, enabling non-blocking asynchronous pipelines (`thenApply`, `thenCompose`, `thenCombine`, `allOf`), explicit timeouts (`orTimeout`, `completeOnTimeout` in Java 9+), and functional error recovery (`exceptionally`, `handle`).

---

## 2. Why It Matters

Blocking on `future.get()` sequentially wastes threads. Fanning out independent downstream calls (`UserService` + `OrderService` + `InventoryService`) concurrently with `CompletableFuture.allOf()` cuts API latency from the *sum* of downstream latencies to the *max* of them.

---

## 3. Internal Working

- Each `CompletableFuture` holds a volatile `result` (either the computed value or an `AltResult` wrapping a `Throwable`) and a Treiber-stack of dependent `Completion` nodes.
- When `complete(val)` runs, it pops and fires all dependent stages.
- **`thenApply` vs `thenApplyAsync`:**
  - Non-`Async` (`thenApply`): Runs either on the **completing thread** (if not yet complete) or on the **calling thread** (if already complete!).
  - `Async` (`thenApplyAsync(fn, customExecutor)`): Always dispatches to the specified `Executor` (or `ForkJoinPool.commonPool()` if omitted).

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.util.concurrent.*;

public class CompletableFutureDemo {
    record User(String name) {}
    record CreditScore(int score) {}
    record LoanDecision(String user, int score) {}

    public static void main(String[] args) {
        ExecutorService ioPool = Executors.newFixedThreadPool(8);

        try {
            CompletableFuture<User> userFuture = CompletableFuture
                    .supplyAsync(() -> fetchUser(), ioPool)
                    .orTimeout(2, TimeUnit.SECONDS); // Java 9+ timeout

            CompletableFuture<CreditScore> scoreFuture = CompletableFuture
                    .supplyAsync(() -> fetchScore(), ioPool)
                    .completeOnTimeout(new CreditScore(650), 1500, TimeUnit.MILLISECONDS); // fallback on timeout

            // Combine two independent async results
            CompletableFuture<LoanDecision> decision = userFuture.thenCombine(scoreFuture,
                    (user, score) -> new LoanDecision(user.name(), score.score()))
                .exceptionally(ex -> {
                    System.err.println("Async failure: " + ex.getMessage());
                    return new LoanDecision("UNKNOWN", 0);
                });

            System.out.println(decision.join());
        } finally {
            ioPool.shutdown();
        }
    }

    static User fetchUser() { return new User("Lakshman"); }
    static CreditScore fetchScore() { return new CreditScore(780); }
}
```

---

## 5. Engineering Decisions

- **Always pass a custom `Executor` to `supplyAsync(..., ioPool)` for I/O work:** Omitting it uses `ForkJoinPool.commonPool()`, which shares `cores - 1` threads across the entire JVM (and starves parallel streams!).
- **`thenApply` vs `thenCompose`:** `thenApply` maps `T -> U` (like `Stream.map`); `thenCompose` flattens `T -> CompletableFuture<U>` (like `Stream.flatMap`).
- **Always attach timeouts** (`orTimeout` / `completeOnTimeout`) on remote calls so slow dependencies don't leak tasks indefinitely.

---

## 6. Common Problems

- **Swallowed errors in `allOf()`:** `CompletableFuture.allOf(f1, f2)` returns `CompletableFuture<Void>`; you must call `f1.join()` / `f2.join()` afterward to retrieve results, and exceptions are wrapped in `CompletionException` (with `.getCause()` holding the real exception).
- **`future.cancel(true)` myth:** Unlike `FutureTask`, `CompletableFuture.cancel(true)` does **NOT** interrupt the running thread—it only completes the future exceptionally with `CancellationException`!

---

## 7. Production Perspective

- In Java 21+, consider **Virtual Threads + `StructuredTaskScope`** (preview in 21, final in 24) as a cleaner, stack-trace-friendly alternative to complex `CompletableFuture` fan-out chains, because each subtask can simply block sequentially and cancellation automatically interrupts sibling subtasks.

---

## 8. Related Topics

- [executors-and-threadpool.md](executors-and-threadpool.md)
- [virtual-threads.md](virtual-threads.md)

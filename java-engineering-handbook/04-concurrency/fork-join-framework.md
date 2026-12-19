# Fork/Join Framework

## 1. Overview

`ForkJoinPool` is a specialized `ExecutorService` designed for divide-and-conquer CPU-bound parallelism (`RecursiveTask<V>`, `RecursiveAction`) using a **work-stealing** scheduling algorithm. It also backs all Java `parallelStream()` executions and default `CompletableFuture.*Async()` calls via `ForkJoinPool.commonPool()`.

---

## 2. Why It Matters

Because `ForkJoinPool.commonPool()` is a JVM-wide singleton shared by parallel streams and async tasks, blocking calls inside it starve unrelated parts of your application. Knowing how work-stealing works also tells you when parallel decomposition helps vs hurts.

---

## 3. Internal Working

- **Work-Stealing Deques:** Each worker thread owns its own double-ended `WorkQueue`:
  - The worker pushes/pops its own forked subtasks from the **top (LIFO)**—maximizing CPU cache locality on recently split subtasks.
  - Idle threads steal large unstarted tasks from the **bottom (FIFO)** of busy workers' queues—minimizing contention with the owner thread!
- **`ManagedBlocker`:** Allows tasks inside a `ForkJoinPool` to notify the pool before blocking so it can temporarily spawn a compensation thread (used internally by `CompletableFuture.get()`/`join()`).

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.util.concurrent.*;

public class ForkJoinDemo {
    static class ParallelSumTask extends RecursiveTask<Long> {
        private static final int THRESHOLD = 10_000;
        private final long[] data;
        private final int start, end;

        ParallelSumTask(long[] data, int start, int end) {
            this.data = data; this.start = start; this.end = end;
        }

        @Override
        protected Long compute() {
            if (end - start <= THRESHOLD) {
                long sum = 0;
                for (int i = start; i < end; i++) sum += data[i];
                return sum;
            }
            int mid = (start + end) >>> 1;
            ParallelSumTask left  = new ParallelSumTask(data, start, mid);
            ParallelSumTask right = new ParallelSumTask(data, mid, end);
            left.fork();                    // push left asynchronously
            long rightResult = right.compute(); // compute right directly on current thread!
            return left.join() + rightResult;
        }
    }

    public static void main(String[] args) {
        long[] arr = new long[100_000];
        java.util.Arrays.fill(arr, 1L);
        try (ForkJoinPool pool = new ForkJoinPool()) {
            System.out.println("Sum = " + pool.invoke(new ParallelSumTask(arr, 0, arr.length)));
        }
    }
}
```

---

## 5. Engineering Decisions

- **Use `ForkJoinPool`:** Pure CPU-bound recursive computations (image processing, matrix/array aggregation, tree traversal) when tasks split cleanly below a threshold ($N > 10{,}000$).
- **Never block on I/O inside `ForkJoinPool.commonPool()`:** Use dedicated thread pools or Virtual Threads instead.
- **Always call `left.fork(); right.compute(); left.join();`:** Calling `left.fork(); right.fork(); left.join(); right.join();` wastes the current thread while creating two queued tasks.

---

## 6. Common Problems

- **Threshold too small (e.g., `THRESHOLD = 10`):** Forking/joining overhead exceeds computation time, making parallel execution slower than a single `for` loop.
- **Assuming `commonPool()` size is large:** On a 2-vCPU container, `commonPool().getParallelism()` is **1**! Only 1 worker thread exists.

---

## 7. Production Perspective

- In containerized Java (`-XX:ActiveProcessorCount` or cgroups), `ForkJoinPool.commonPool()` automatically sizes to `availableProcessors() - 1` (minimum 1). Always check CPU quota (`limits.cpu` in Kubernetes) because a pod given `2` CPU cores has only 1 `commonPool` worker thread!

---

## 8. Related Topics

- [executors-and-threadpool.md](executors-and-threadpool.md)
- [Module 03 — Stream API](../03-functional-java/stream-api.md)

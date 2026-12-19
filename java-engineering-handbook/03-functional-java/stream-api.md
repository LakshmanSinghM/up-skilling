# Stream API

## 1. Overview

A `Stream<T>` is a single-use, lazy pipeline of data transformations—not a data structure. Intermediate operations (`filter`, `map`, `limit`) merely build pipeline stages; no elements move until a **terminal operation** (`toList`, `collect`, `count`, `findFirst`) triggers pull-based execution.

---

## 2. Why It Matters

Understanding lazy vertical execution ("loop fusion") explains why `stream.filter().map().findFirst()` stops after finding the first match rather than processing all 1 million items, and why misuse of `parallelStream()` inside Spring Boot servers causes thread-pool starvation.

---

## 3. Internal Working

### Vertical Execution (Loop Fusion) & Short-Circuiting
Each element flows **vertically** through stateless stages (`filter` -> `map`) one by one before the next element is pulled—no intermediate `List` is allocated between stages!
- **Stateless intermediate ops:** `filter`, `map`, `flatMap`, `peek`.
- **Stateful intermediate ops (buffering barrier):** `sorted`, `distinct`, `limit`/`skip` (on parallel streams). `sorted()` must buffer all upstream elements before emitting the first element downstream.
- **Short-circuiting ops:** `findFirst`, `anyMatch`, `allMatch`, `noneMatch`, `limit`.

### Parallel Streams Internals
Uses `Spliterator.trySplit()` to divide work recursively across **`ForkJoinPool.commonPool()`** (sized by default to `CPU cores - 1`).

---

## 4. Code Implementation

```java
package com.example.functional;

import java.util.*;
import java.util.stream.*;

public class StreamApiDemo {
    record Order(String id, String status, long amountCents) {}

    public static void main(String[] args) {
        List<Order> orders = List.of(
            new Order("O1", "PAID", 1500),
            new Order("O2", "CANCELLED", 900),
            new Order("O3", "PAID", 3200),
            new Order("O4", "PAID", 500)
        );

        // Lazy pipeline: processes O1, skips O2, processes O3, sorts, maps -> unmodifiable List (Java 16+)
        List<String> highValuePaidIds = orders.stream()
                .filter(o -> "PAID".equals(o.status()))
                .filter(o -> o.amountCents() > 1000)
                .sorted(Comparator.comparingLong(Order::amountCents).reversed())
                .map(Order::id)
                .toList();

        System.out.println(highValuePaidIds); // [O3, O1]

        // Primitive IntStream avoids boxing
        long totalPaid = orders.stream()
                .filter(o -> "PAID".equals(o.status()))
                .mapToLong(Order::amountCents)
                .sum();
        System.out.println("Total paid cents: " + totalPaid); // 5200
    }
}
```

---

## 5. Engineering Decisions

- **Use `Stream` when:** Chaining declarative filter/map/group transformations over collections.
- **Use a plain `for` loop when:** Mutating local accumulators with complex early-break/continue logic, throwing checked exceptions cleanly, or writing latency-critical inner loops over primitive arrays (where Streams allocate iterator/sink wrappers).
- **Never use `parallelStream()` for I/O** (DB queries, REST calls): It blocks the shared `ForkJoinPool.commonPool()`, starving unrelated components across the entire JVM! Reserve `parallelStream()` strictly for pure CPU-bound math over large datasets ($N > 10{,}000$) after benchmarking.

---

## 6. Common Problems

- **Reusing a stream:** Calling a second terminal op throws `IllegalStateException: stream has already been operated upon or closed`.
- **Infinite stream without `limit()`:** `Stream.iterate(0, n -> n + 1).sorted().findFirst()` hangs forever because `sorted()` waits for the end of an infinite stream!
- **`peek()` in production:** Intended only for debugging; if the terminal op doesn't need all elements (e.g., `count()` in Java 9+ when stream size is known!), `peek()` and `map()` may be **optimized away** completely!

---

## 7. Production Perspective

- In Java 16+, prefer `.toList()` over `.collect(Collectors.toList())` unless you explicitly require a mutable list.
- Always close I/O-backed streams (`Files.lines()`, JPA `Stream<Entity>`) using `try-with-resources`.

---

## 8. Related Topics

- [stream-advanced.md](stream-advanced.md)
- [Module 04 — Fork/Join Framework](../04-concurrency/fork-join-framework.md)

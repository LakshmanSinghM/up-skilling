# Concurrent Collections

## 1. Overview

`java.util.concurrent` provides scalable thread-safe collections designed without coarse single-lock bottlenecks: `ConcurrentHashMap` (CAS + per-bin locking), `ConcurrentSkipListMap` (lock-free sorted map), `CopyOnWriteArrayList`, and bounded/unbounded `BlockingQueue` implementations.

---

## 2. Why It Matters

`Collections.synchronizedMap(new HashMap<>())` serializes every `get()` and `put()` behind one global mutex, collapsing multi-core throughput. Conversely, assuming `ConcurrentHashMap` makes multi-step `if (!map.containsKey(k)) map.put(k, v)` atomic causes subtle race conditions unless atomic methods (`computeIfAbsent`, `merge`) are used.

---

## 3. Internal Working

### `ConcurrentHashMap` (Java 8–21)
- Dropped Java 7 `Segment` locks in favor of an array of `Node<K,V>[] table` (with tree bins at threshold 8).
- **Reads (`get()`):** **Completely lock-free** using `volatile` reads (`U.getReferenceAcquire`).
- **Inserts into empty bin:** Uses lock-free **CAS** (`compareAndSet`).
- **Inserts/updates on occupied bin:** `synchronized` **only on the first `Node` of that specific bucket**, giving granular per-bucket concurrency!
- **Size tracking:** Uses a striped `CounterCell[]` (like `LongAdder`) instead of a single atomic counter so concurrent puts don't contend on `size()`.
- **Prohibits `null` keys and `null` values** (otherwise `map.get(k) == null` is ambiguous between "key missing" and "value is null" under concurrency).

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.util.concurrent.*;
import java.util.concurrent.atomic.LongAdder;

public class ConcurrentCollectionsDemo {
    public static void main(String[] args) throws InterruptedException {
        ConcurrentMap<String, LongAdder> hitCounts = new ConcurrentHashMap<>();

        // Atomic thread-safe initialization + lock-free striped increment
        hitCounts.computeIfAbsent("/api/orders", k -> new LongAdder()).increment();
        hitCounts.computeIfAbsent("/api/orders", k -> new LongAdder()).increment();
        System.out.println("Hits: " + hitCounts.get("/api/orders").sum()); // 2

        // Concurrent Set via ConcurrentHashMap
        var activeUsers = ConcurrentHashMap.<String>newKeySet();
        activeUsers.add("user-1");

        // Bounded BlockingQueue for Producer-Consumer backpressure
        BlockingQueue<String> queue = new ArrayBlockingQueue<>(100);
        queue.put("event-1");          // blocks if full
        String item = queue.take();    // blocks if empty
        System.out.println("Consumed: " + item);
    }
}
```

---

## 5. Engineering Decisions

- **Use `ConcurrentHashMap`:** Default concurrent map (and `ConcurrentHashMap.newKeySet()` for concurrent sets).
- **Use `ConcurrentSkipListMap`:** When concurrent sorted keys or range scans (`subMap`) are needed.
- **Use `ArrayBlockingQueue` / `LinkedBlockingQueue`:** Producer-consumer pipelines (`ArrayBlockingQueue` avoids node allocation; `LinkedBlockingQueue` uses separate put/take locks for higher throughput when producer & consumer contend).

---

## 6. Common Problems

- **Check-then-act race on `ConcurrentHashMap`:**
  `if (!map.containsKey(k)) map.put(k, v);` is **NOT** atomic! Use `putIfAbsent(k, v)` or `computeIfAbsent(k, fn)`.
- **Recursive update deadlock in `computeIfAbsent`:** Calling `map.computeIfAbsent(k2, ...)` inside the mapping lambda of `map.computeIfAbsent(k1, ...)` can **deadlock** in Java 8–21 if `k1` and `k2` hash to the same bin! Keep mapping functions pure and non-reentrant.
- **Slow `computeIfAbsent` in Java 8 on key hit:** In Java 8, `computeIfAbsent` always acquired `synchronized` briefly or checked; fixed in Java 9+, or check `map.get(k)` first if the fast-path hit rate is >99%.

---

## 7. Production Perspective

- On Java 21, `ConcurrentHashMap.computeIfAbsent()` uses `synchronized` on the bucket node—if the mapping lambda performs blocking database/HTTP I/O, it pins virtual threads and blocks other keys in the same bucket! Never do I/O inside `ConcurrentHashMap.compute*` lambdas.

---

## 8. Related Topics

- [Module 02 — Map Internals](../02-collections/map-internals.md)
- [atomic-operations.md](atomic-operations.md)
- [concurrency-patterns.md](concurrency-patterns.md)

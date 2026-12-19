# Atomic Operations and Lock-Free Programming

## 1. Overview

`java.util.concurrent.atomic` (`AtomicInteger`, `AtomicLong`, `AtomicReference`, `LongAdder`, `AtomicStampedReference`) provides thread-safe single-variable updates without OS-level locks using hardware **Compare-And-Swap (CAS)** instructions.

---

## 2. Why It Matters

Lock-free atomics eliminate thread blocking and context switches under low-to-moderate contention. Under heavy multi-core write contention on a single counter (e.g., metrics/request counters), `LongAdder` outperforms `AtomicLong` by an order of magnitude by striping updates across cells.

---

## 3. Internal Working

### Hardware CAS (`CMPXCHG` on x86, `LDXR/STXR` / `CAS` on ARM64)
`compareAndSet(expected, update)` atomically checks if the memory address still holds `expected`; if yes, writes `update` and returns `true`; otherwise fails and retries in a spin-loop (`getAndIncrement`).
- **ABA Problem:** Thread 1 reads `A`, pauses; Thread 2 changes `A -> B -> A`; Thread 1 resumes, sees `A`, and CAS succeeds unaware of intermediate changes. Solved via `AtomicStampedReference` (pairs reference with an `int` version stamp).
- **`LongAdder` (Java 8+):** Maintains a base value plus an array of `@Contended` `Cell`s. Contended threads hash to separate cells (zero false sharing!), summing lazily only when `.sum()` is called.

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.util.concurrent.atomic.*;

public class AtomicDemo {
    record ConfigState(int version, int maxRetries) {}

    public static void main(String[] args) {
        // 1. AtomicInteger — CAS spin loop for atomic read-modify-write
        AtomicInteger idSeq = new AtomicInteger(100);
        int nextId = idSeq.incrementAndGet(); // 101

        // 2. LongAdder — far faster than AtomicLong for write-heavy metrics counters
        LongAdder requestsTotal = new LongAdder();
        requestsTotal.increment();
        System.out.println("Total: " + requestsTotal.sum());

        // 3. AtomicReference — lock-free atomic state transition
        AtomicReference<ConfigState> stateRef = new AtomicReference<>(new ConfigState(1, 3));
        stateRef.updateAndGet(prev -> new ConfigState(prev.version() + 1, 5));
        System.out.println("Updated state: " + stateRef.get());
    }
}
```

---

## 5. Engineering Decisions

- **Use `AtomicInteger` / `AtomicLong`:** Sequence generators, state machine enums (`AtomicReference<Status>`), single-flag compare-and-set (`AtomicBoolean.compareAndSet(false, true)`).
- **Use `LongAdder` / `LongAccumulator`:** High-throughput counters/telemetry where writes vastly outnumber reads (`sum()`).
- **Use `synchronized` / `ReentrantLock`:** Whenever **multiple** fields must change together atomically (invariants spanning 2+ variables).

---

## 6. Common Problems

- **Composite race on two atomics:** `if (atomicA.get() > 0) atomicB.incrementAndGet();` is **NOT** atomic across `A` and `B`! Put multi-field invariants inside one immutable `record` held in a single `AtomicReference`, or use a lock.
- **Misusing `AtomicLong` for metrics at 100k RPS:** Causes massive CPU cache-line bouncing; switch to `LongAdder` (Micrometer `Counter` uses `LongAdder`/`DoubleAdder` patterns internally).

---

## 7. Production Perspective

- `VarHandle` (Java 9+) allows library authors to perform CAS directly on ordinary `volatile` fields (`AtomicIntegerFieldUpdater` replacement) without allocating wrapper `AtomicInteger` objects per entity.

---

## 8. Related Topics

- [java-memory-model.md](java-memory-model.md)
- [synchronization.md](synchronization.md)

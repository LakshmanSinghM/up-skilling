# Java Memory Model (JMM)

## 1. Overview

The Java Memory Model (JSR-133) defines the exact rules under which writes made by one thread are guaranteed to become visible to another thread, across CPU store buffers, L1/L2 caches, and JIT compiler reorderings.

---

## 2. Why It Matters

Modern CPUs and the JIT compiler routinely reorder instructions for speed. Code that works on your laptop can fail intermittently in production on multi-socket ARM/x86 servers unless a formal **happens-before** edge connects writer and reader.

---

## 3. Internal Working

### Key Happens-Before Rules
If action **A happens-before B**, then all memory writes performed before A are guaranteed visible to B:
1. **Program Order:** Within a single thread, earlier action happens-before later action (as-if-serial semantics).
2. **Monitor Lock Rule:** Unlocking a monitor happens-before every subsequent lock of the *same* monitor.
3. **`volatile` Variable Rule:** A write to a `volatile` field happens-before every subsequent read of that *same* `volatile` field.
4. **Thread Start / Join:** `thread.start()` happens-before any action in the started thread; all actions in a thread happen-before `thread.join()` returns.
5. **`final` Field Freeze (Safe Publication):** Properly constructed objects (where `this` does not escape the constructor) guarantee all threads see the initialized values of `final` fields without synchronization!
6. **Transitivity:** If `A -> B` and `B -> C`, then `A -> C`.

### False Sharing & `@Contended`
CPU caches transfer memory in 64-byte **cache lines**. If Thread 1 updates `volatile long counterA` and Thread 2 updates `volatile long counterB` sitting in the same 64-byte cache line, the CPU cores invalidate each other's L1 cache line on every write (**false sharing**), destroying throughput.

---

## 4. Code Implementation

```java
package com.example.concurrency;

public class JmmPublicationDemo {

    // Safe publication via immutable object + volatile reference swap
    public record RoutingTable(String primaryHost, int timeoutMs) {}

    private volatile RoutingTable currentConfig = new RoutingTable("db1.prod", 2000);

    public void reloadConfig(String newHost, int newTimeout) {
        // 1. final fields inside record are frozen before reference is stored
        // 2. volatile write creates a happens-before edge for all readers
        this.currentConfig = new RoutingTable(newHost, newTimeout);
    }

    public RoutingTable getConfig() {
        return this.currentConfig; // guaranteed to see fully initialized fields
    }
}
```

---

## 5. Engineering Decisions

- **Immutable objects (`final` fields / `record`) + `volatile` reference swap** is the cleanest lock-free way to hot-reload configuration across worker threads.
- **Avoid leaking `this` from constructors** (e.g., registering `eventBus.register(this)` or starting a thread inside a constructor)—that breaks `final`-field safe publication guarantees.

---

## 6. Common Problems

- **Visibility bug without `volatile`:** `boolean stop = false;` inside a `while (!stop)` loop gets hoisted by the JIT C2 compiler into `if (!stop) while (true) {}`—loop spins forever even after another thread sets `stop = true`!
- **Piggybacking unintentionally:** Relying on undocumented ordering without an explicit happens-before edge (`volatile`, `synchronized`, `Atomic*`, `ConcurrentHashMap`, `ExecutorService.submit`).

---

## 7. Production Perspective

- `LongAdder` and `ForkJoinPool` use `@jdk.internal.vm.annotation.Contended` padding internally to avoid false sharing across CPU cores under high contention.

---

## 8. Related Topics

- [synchronization.md](synchronization.md)
- [atomic-operations.md](atomic-operations.md)

# Synchronization, Monitors, and volatile

## 1. Overview

`synchronized` enforces **mutual exclusion** (atomicity) and **memory visibility** using the intrinsic monitor lock attached to every Java object. `volatile` guarantees **visibility** and **ordering** without locking—but does **not** make compound read-modify-write operations (`count++`) atomic.

---

## 2. Why It Matters

Using `volatile` on a shared counter (`count++`) still loses updates under concurrency. Conversely, overusing coarse `synchronized` methods creates thread contention bottlenecks (and prior to Java 24, pins virtual threads).

---

## 3. Internal Working

- **Object Monitor & Mark Word:** Every JVM object header has a **Mark Word** storing lock state. HotSpot escalates locks adaptively: thin/lightweight lock (CAS on stack frame) -> inflated OS mutex (`ObjectMonitor` with `EntryList` and `WaitSet`) under contention. (Biased locking was deprecated in Java 15 and removed in Java 21.)
- **Reentrancy:** Monitor tracks an owner thread reference + recursion count—a thread holding `lock` can re-enter another `synchronized(lock)` block without deadlocking itself.
- **`wait()` / `notifyAll()`:** Must be called while holding the object's monitor (`IllegalMonitorStateException` otherwise). Always guard `wait()` inside a **`while` loop** (never `if`) to handle spurious wakeups!
- **`volatile`:** Compiles to memory barriers/fences (`StoreLoad` etc. on x86/ARM) forcing writes straight to shared cache/RAM and preventing compiler/CPU reordering across the `volatile` access.

---

## 4. Code Implementation

```java
package com.example.concurrency;

public class SynchronizationDemo {
    private final Object monitor = new Object();
    private int count = 0;
    private volatile boolean shutdownRequested = false; // single-writer status flag -> volatile is ideal

    // Synchronized block on a private final lock object (safer than 'synchronized void' on 'this')
    public void increment() {
        synchronized (monitor) {
            count++;
        }
    }

    public int getCount() {
        synchronized (monitor) {
            return count; // BOTH read and write must synchronize on the SAME monitor for visibility!
        }
    }

    public void requestShutdown() {
        shutdownRequested = true; // immediately visible to worker loops
    }
}
```

---

## 5. Engineering Decisions

- **Use `volatile`:** Simple state flags written independently (`volatile boolean running`), or safe publication of an immutable reference (`volatile Config currentConfig`)—and classic Double-Checked Locking (`volatile Singleton instance`).
- **Use `synchronized(privateLock)`:** Short critical sections with low contention. Prefer a private lock object over `synchronized` on `this` or `Foo.class` so external callers cannot accidentally deadlock on your monitor.
- **Use `ReentrantLock` / `Atomic*`:** When you need `tryLock(timeout)`, interruptible waiting, multiple `Condition` queues, or lock-free CAS counters.

---

## 6. Common Problems

- **Synchronizing `write` without synchronizing `read`:** A getter reading `count` without `synchronized` can see stale cached CPU values.
- **Synchronizing on boxed primitives (`Integer`), `String` literals, or reassigned fields:** `synchronized ("LOCK")` shares the JVM String Pool intern across unrelated classes!
- **Forgetting `volatile` in Double-Checked Locking:** Without `volatile`, another thread can observe a non-null half-constructed object due to instruction reordering (`allocate` -> `assign ref` -> `run constructor`).

---

## 7. Production Perspective

- On Java 21 (before Java 24 JEP 491), entering a `synchronized` block that performs blocking I/O pins the virtual thread to its carrier OS thread. Use `ReentrantLock` for I/O-wrapping critical sections on Java 21.

---

## 8. Related Topics

- [java-memory-model.md](java-memory-model.md)
- [locks-and-conditions.md](locks-and-conditions.md)
- [atomic-operations.md](atomic-operations.md)

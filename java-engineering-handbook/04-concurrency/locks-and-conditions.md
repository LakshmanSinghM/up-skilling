# Locks and Conditions

## 1. Overview

`java.util.concurrent.locks` (`ReentrantLock`, `ReentrantReadWriteLock`, `StampedLock`) provides explicit locking with timeouts (`tryLock`), interruptible acquisition (`lockInterruptibly`), fairness policies, multiple `Condition` wait-sets, and optimistic reads.

---

## 2. Why It Matters

`synchronized` blocks forever if a lock is held by a stalled thread—you cannot time out or cancel waiting. Explicit `tryLock(timeout)` prevents cascading thread exhaustion and eliminates unrecoverable deadlocks.

---

## 3. Internal Working

`ReentrantLock` delegates to **AQS (`AbstractQueuedSynchronizer`)**:
- Maintains a `volatile int state` (0 = unlocked, >0 = hold count for reentrancy) updated via CAS.
- Contended threads are parked (`LockSupport.park`) into a FIFO **CLH doubly-linked wait queue**.
- **Non-fair (default):** Newly arriving threads attempt CAS barge-in before waking queued threads—dramatically higher throughput by avoiding thread-wakeup latency.
- **Fair (`new ReentrantLock(true)`):** Strict FIFO ordering; prevents starvation at a significant throughput penalty.
- **`StampedLock` (Java 8+):** Not reentrant! Provides `tryOptimisticRead()` which reads without acquiring any lock and validates afterward via a `stamp` version check.

---

## 4. Code Implementation

```java
package com.example.concurrency;

import java.util.concurrent.TimeUnit;
import java.util.concurrent.locks.*;

public class LocksDemo {
    private final ReentrantLock lock = new ReentrantLock();
    private final Condition notEmpty = lock.newCondition();
    private String item;

    public void put(String value) throws InterruptedException {
        lock.lock();
        try {
            this.item = value;
            notEmpty.signal(); // wakes only threads waiting on this specific Condition
        } finally {
            lock.unlock();     // MUST be in finally!
        }
    }

    public boolean tryProcessWithTimeout(long timeoutMs) throws InterruptedException {
        if (!lock.tryLock(timeoutMs, TimeUnit.MILLISECONDS)) {
            return false; // fail fast instead of hanging or deadlocking
        }
        try {
            System.out.println("Processing: " + item);
            return true;
        } finally {
            lock.unlock();
        }
    }

    // Deadlock-free transfer using deterministic lock ordering
    public static void transfer(Account a, Account b, long amount) {
        Account first  = a.id < b.id ? a : b;
        Account second = a.id < b.id ? b : a;
        first.lock.lock();
        try {
            second.lock.lock();
            try {
                a.balance -= amount;
                b.balance += amount;
            } finally { second.lock.unlock(); }
        } finally { first.lock.unlock(); }
    }

    static class Account {
        final long id;
        long balance;
        final ReentrantLock lock = new ReentrantLock();
        Account(long id, long balance) { this.id = id; this.balance = balance; }
    }
}
```

---

## 5. Engineering Decisions

- **Use `ReentrantLock`:** When you need `tryLock(timeout)`, multiple `Condition` variables (e.g., `notFull` vs `notEmpty` in bounded queues), or virtual-thread-friendly locking on Java 21.
- **Use `ReadWriteLock` / `StampedLock`:** Only when reads vastly outnumber writes **and** the read critical section does non-trivial work (otherwise `ConcurrentHashMap` or `volatile` snapshot is faster).

---

## 6. Common Problems

- **Missing `finally { lock.unlock(); }`:** Any exception inside the critical section permanently leaks the lock, freezing all future threads.
- **Re-entering `StampedLock`:** `StampedLock` is **not reentrant**—calling `writeLock()` twice on the same thread deadlocks yourself!
- **Condition `await()` without a `while` predicate loop:** Vulnerable to spurious wakeups or stolen signals.

---

## 7. Production Perspective

- Lock acquisition time (via Micrometer or JFR `JavaMonitorEnter` / `ThreadPark` events) quickly reveals contention hot spots in thread dumps. Always prefer lock-ordering (`min(id), max(id)`) or `tryLock` with backoff to eliminate deadlocks by construction.

---

## 8. Related Topics

- [synchronization.md](synchronization.md)
- [concurrency-patterns.md](concurrency-patterns.md)

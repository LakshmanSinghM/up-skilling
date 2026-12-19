# Module 04 — Concurrency

Multi-threading fundamentals, the Java Memory Model (JMM), locking, thread pools, `CompletableFuture`, concurrent collections, atomics, Fork/Join, and Java 21 Virtual Threads.

---

## Contents

| File | Concept |
|------|---------|
| [threads-and-lifecycle.md](threads-and-lifecycle.md) | `Thread.State`, cooperative interruption, daemon threads, `UncaughtExceptionHandler` |
| [synchronization.md](synchronization.md) | Object monitors, `synchronized`, `wait`/`notifyAll`, `volatile` |
| [java-memory-model.md](java-memory-model.md) | Visibility, reordering, happens-before rules, safe publication, false sharing |
| [locks-and-conditions.md](locks-and-conditions.md) | `ReentrantLock`, `Condition`, `ReadWriteLock`, `StampedLock`, deadlock prevention |
| [executors-and-threadpool.md](executors-and-threadpool.md) | `ThreadPoolExecutor` internals, queue sizing, rejection policies, graceful shutdown |
| [future-and-completable-future.md](future-and-completable-future.md) | `CompletableFuture` async composition, custom executors, timeouts, exception handling |
| [concurrent-collections.md](concurrent-collections.md) | `ConcurrentHashMap`, `BlockingQueue`, `ConcurrentSkipListMap`, `CopyOnWriteArrayList` |
| [atomic-operations.md](atomic-operations.md) | CAS hardware instructions, `AtomicInteger`, `LongAdder`, `AtomicReference`, ABA |
| [fork-join-framework.md](fork-join-framework.md) | Work-stealing queues, `RecursiveTask`, `commonPool()` pitfalls |
| [virtual-threads.md](virtual-threads.md) | Java 21 Project Loom carrier mounting, pinning, `StructuredTaskScope`, `ScopedValue` |
| [concurrency-patterns.md](concurrency-patterns.md) | Producer-consumer, `Semaphore`, `CountDownLatch`, `CyclicBarrier`, `ThreadLocal` leaks |

---

## Prerequisites

- [Module 01 — Memory and References](../01-core-java/memory-and-references.md)
- [Module 02 — Collections](../02-collections/README.md)

## What Comes Next

- [Module 05 — JVM Internals](../05-jvm-internals/README.md)

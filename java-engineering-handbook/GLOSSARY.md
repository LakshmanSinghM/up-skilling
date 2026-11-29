# Glossary

Concise definitions for JVM, Java, and concurrency terminology used throughout this handbook.

---

**Autoboxing** — Automatic conversion of a primitive value (e.g., `int`) to its wrapper class (`Integer`). Happens implicitly when assigning to a reference type or passing to a method expecting an object.

**Barrier** — A synchronization point where threads wait until all participants have reached it. See `CyclicBarrier`, `CountDownLatch`.

**Bytecode** — Platform-independent instruction set compiled from Java source code. Stored in `.class` files and executed by the JVM.

**CAS (Compare-And-Swap)** — A hardware-level atomic instruction. Reads a value, compares it to an expected value, and writes a new value only if they match. Basis for `AtomicInteger`, `ConcurrentHashMap`, and lock-free algorithms.

**ClassLoader** — JVM component that loads `.class` files into memory. The three built-in loaders are Bootstrap, Extension (Platform in Java 9+), and Application.

**Classloading** — The three-phase process of loading a class: Load → Link (verify, prepare, resolve) → Initialize.

**Covariant return type** — A subclass method can override a parent method and declare a more specific return type (a subtype of the parent's return type).

**Daemon thread** — A background thread that is terminated automatically when all non-daemon threads finish. JVM does not wait for daemon threads to complete before exiting.

**Deoptimization** — The JIT compiler reverting optimized compiled code back to interpreted execution when an optimization assumption is violated (e.g., a method is overridden after being inlined).

**Double-checked locking** — A pattern for lazy singleton initialization using `volatile` and `synchronized`. Correct only when the field is declared `volatile`.

**Eden space** — The area in the young generation heap where new objects are allocated.

**Effectively final** — A local variable or parameter that is not declared `final` but is never reassigned after initialization. Can be used in lambdas and anonymous classes.

**Escape analysis** — JIT optimization that determines whether an object can be allocated on the stack instead of the heap if it does not escape the creating method.

**GC root** — An object that is always considered reachable: local variables, static fields, JNI references, active thread stacks. GC traces reachability from GC roots.

**G1 GC** — Garbage-First Garbage Collector. Region-based, concurrent collector. Default GC in Java 9+. Designed for large heaps with predictable pause targets.

**Happens-before** — A guarantee in the Java Memory Model: if action A happens-before action B, then A's memory writes are visible to B. `volatile` writes, `synchronized` exit, and thread start establish happens-before relationships.

**Heap** — The runtime memory area where all object instances and arrays are allocated. Shared across threads. Subject to GC.

**HotSpot** — Oracle's JVM implementation. The default JVM for most Java installations. Uses JIT compilation.

**Integer cache** — JVM caches `Integer` objects from -128 to 127. `Integer.valueOf(100) == Integer.valueOf(100)` is `true`. `Integer.valueOf(200) == Integer.valueOf(200)` is `false`.

**JDK (Java Development Kit)** — The complete package for Java development: JRE + compiler (`javac`) + tools (`jstack`, `jmap`, `jconsole`, etc.).

**JIT (Just-In-Time Compiler)** — Part of the JVM that compiles frequently executed bytecode to native machine code at runtime for performance. HotSpot uses tiered compilation (C1 → C2).

**JMM (Java Memory Model)** — The specification defining how threads interact through memory. Governs visibility, ordering, and atomicity of memory operations.

**JRE (Java Runtime Environment)** — The minimal package needed to run Java applications: JVM + standard class libraries. Does not include developer tools.

**JVM (Java Virtual Machine)** — The runtime that executes Java bytecode. Provides memory management, garbage collection, JIT compilation, and thread management.

**Livelock** — Two or more threads continuously change state in response to each other but make no forward progress. Similar to deadlock but threads are not blocked.

**Lock striping** — Technique used in `ConcurrentHashMap` to reduce lock contention by using multiple independent locks for different segments/buckets instead of one global lock.

**Memory barrier** — A CPU instruction that prevents reordering of memory operations across the barrier point. `volatile` reads and writes insert barriers.

**Metaspace** — The JVM memory region (native memory, not heap) that stores class metadata. Replaced PermGen in Java 8. Unbounded by default; set `-XX:MaxMetaspaceSize` explicitly.

**Monitor** — The synchronization mechanism associated with every Java object. Used by `synchronized` blocks and methods. A thread acquires the monitor on `enter` and releases it on `exit`.

**Off-heap memory** — Memory allocated outside the JVM heap, managed via `Unsafe`, `ByteBuffer.allocateDirect()`, or the Foreign Memory API. Not subject to GC.

**PermGen** — Permanent Generation. The pre-Java 8 memory region for class metadata. Replaced by Metaspace in Java 8.

**PhantomReference** — A reference type that is enqueued after the object has been finalized but before its memory is reclaimed. Used for pre-mortem cleanup.

**Platform thread** — A Java thread that maps 1:1 to an OS thread. Used in all Java versions; contrasted with virtual threads introduced in Java 21.

**PECS** — Producer Extends, Consumer Super. Mnemonic for wildcard usage in generics: use `? extends T` when reading from a structure, `? super T` when writing to it.

**Safepoint** — A point in bytecode execution where the JVM can safely pause all threads (e.g., for GC). Threads run to the nearest safepoint, not stop immediately.

**SoftReference** — A reference type that the GC clears only when memory is low. Suitable for memory-sensitive caches.

**Stack** — The per-thread memory area storing stack frames. Each frame holds local variables and the operand stack for the current method call. Not subject to GC.

**Stop-the-world pause** — A GC phase where all application threads are suspended. During this pause, the GC performs work that requires a consistent heap view.

**Survivor space** — Two areas (S0, S1) in the young generation heap. Objects that survive Eden GC are moved to a survivor space.

**Type erasure** — The process by which generic type parameters are removed at compile time and replaced with their bounds (or `Object` if unbounded). Generic type info is not available at runtime.

**Virtual thread** — A lightweight thread introduced in Java 21. Managed by the JVM, not the OS. Thousands can be created without exhausting OS thread limits. Ideal for I/O-bound workloads.

**Volatile** — A Java keyword that guarantees: (1) reads/writes to the field are always from main memory, not thread-local caches; (2) prevents instruction reordering around the read/write. Does not make compound actions atomic.

**WeakReference** — A reference type that the GC can collect even if the object is weakly reachable. Used in `WeakHashMap`.

**Work-stealing** — A scheduling algorithm used by `ForkJoinPool`. Idle threads steal tasks from the queue of busy threads, improving CPU utilization for recursive parallel workloads.

**ZGC** — Z Garbage Collector. A concurrent, low-latency GC with sub-millisecond pause times. Production-ready from Java 15. Scales to multi-terabyte heaps.

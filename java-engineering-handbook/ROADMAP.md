# Learning Roadmap

Ten sequential phases. Each builds on the previous. Do not skip phases — later modules depend on internals explained earlier.

---

## Phase Overview

| Phase | Module | Topic | Estimated Hours | Prerequisite |
|-------|--------|-------|----------------|--------------|
| 1 | 01 | Core Java | 20h | None |
| 2 | 02 | Collections | 15h | Phase 1 |
| 3 | 03 | Functional Java | 15h | Phase 1 |
| 4 | 04 | Concurrency | 25h | Phases 1–3 |
| 5 | 05 | JVM Internals | 20h | Phases 1–4 |
| 6 | 06 | Java 8–21 Versions | 10h | Phases 1–5 |
| 7 | 07 | Performance & Debugging | 20h | Phases 1–6 |
| 8 | 08 | Production Java | 15h | Phases 1–7 |
| 9 | 09 | Spring Integration | 15h | Phases 1–8 |
| 10 | 10 | Engineering Patterns | 10h | Phases 1–9 |
| — | Labs | Hands-on exercises | 30h | Per module |
| — | Projects | Capstone implementations | 40h | All phases |

**Total: ~235 hours** of focused engineering study and implementation.

---

## Phase 1 — Core Java (20h)

**Goal:** Understand Java at the language and runtime level, not just the syntax.

Topics in order:
1. `java-fundamentals.md` — JVM lifecycle, type system, pass-by-value
2. `oop-and-design-principles.md` — Inheritance, polymorphism, equals/hashCode
3. `strings-and-immutability.md` — String pool, StringBuilder internals
4. `memory-and-references.md` — Stack/heap, reference types, GC eligibility
5. `wrapper-classes-and-types.md` — Autoboxing traps, BigDecimal
6. `exception-handling.md` — Checked vs unchecked, try-with-resources
7. `arrays-and-algorithms.md` — Array internals, sorting algorithms
8. `generics.md` — Type erasure, wildcards, PECS
9. `reflection-and-annotations.md` — Class inspection, custom annotations
10. `io-and-nio.md` — File I/O, NIO.2, serialization

**Practical:** Complete `labs/collections/01-array-exercises.md`

---

## Phase 2 — Collections (15h)

**Goal:** Understand how the JCF is implemented, not just what it does.

Topics in order:
1. `collections-overview.md` — JCF hierarchy, Iterable, Iterator
2. `list-internals.md` — ArrayList (array resizing), LinkedList (doubly-linked node)
3. `map-internals.md` — HashMap (hash table, treeify), LinkedHashMap, TreeMap (red-black tree)
4. `set-internals.md` — HashSet, LinkedHashSet, TreeSet
5. `queue-and-deque.md` — ArrayDeque, PriorityQueue (binary heap)
6. `comparators-and-ordering.md` — Comparable, Comparator, natural ordering
7. `collections-utility.md` — Collections class, unmodifiable views, copy-on-write

**Practical:** Complete `labs/collections/02-map-exercises.md` and `03-set-exercises.md`

---

## Phase 3 — Functional Java (15h)

**Goal:** Write expressive, declarative Java using lambdas and streams correctly.

Topics in order:
1. `functional-interfaces.md` — Function, Predicate, Consumer, Supplier, BiFunction
2. `lambdas-and-closures.md` — Effectively final, method references, closure semantics
3. `stream-api.md` — Pipeline model, lazy evaluation, terminal vs intermediate operations
4. `stream-advanced.md` — flatMap, reduce, collect, Collectors, groupingBy
5. `optional.md` — Null avoidance, Optional chaining, anti-patterns
6. `method-references.md` — Four types: static, instance, constructor, arbitrary instance
7. `functional-patterns.md` — Composition, currying, partial application

**Practical:** Complete `labs/collections/04-stream-exercises.md`

---

## Phase 4 — Concurrency (25h)

**Goal:** Write correct, performant multi-threaded code and understand Java's memory model.

Topics in order:
1. `threads-and-lifecycle.md` — Thread states, daemon threads, ThreadGroup
2. `synchronization.md` — synchronized, volatile, happens-before, monitor
3. `java-memory-model.md` — Visibility, ordering, happens-before rules
4. `locks-and-conditions.md` — ReentrantLock, ReadWriteLock, StampedLock
5. `executors-and-threadpool.md` — ThreadPoolExecutor, Executors factory, rejection policies
6. `future-and-completable-future.md` — Future limitations, CompletableFuture pipeline
7. `concurrent-collections.md` — ConcurrentHashMap, CopyOnWriteArrayList, BlockingQueue
8. `atomic-operations.md` — AtomicInteger, AtomicReference, compare-and-swap
9. `fork-join-framework.md` — RecursiveTask, work-stealing algorithm
10. `virtual-threads.md` — Project Loom, structured concurrency (Java 21)
11. `concurrency-patterns.md` — Producer-consumer, reader-writer, thread-local patterns

**Practical:** Complete `labs/concurrency/` labs 01–06

---

## Phase 5 — JVM Internals (20h)

**Goal:** Understand what happens between source code and execution.

Topics in order:
1. `jvm-architecture.md` — Runtime data areas, class file structure
2. `class-loading.md` — Bootstrap/extension/application classloaders, loading phases
3. `bytecode-and-jit.md` — javap, bytecode instructions, JIT compilation tiers
4. `garbage-collection.md` — GC algorithms, G1, ZGC, Shenandoah, generational GC
5. `memory-layout.md` — Object header, compressed oops, field alignment
6. `safepoints-and-pauses.md` — Stop-the-world, GC pauses, safepoint operations
7. `jvm-flags-and-tuning.md` — Key flags, heap sizing, GC selection

**Practical:** Complete `labs/jvm/` labs 01–04

---

## Phase 6 — Java 8–21 Version Evolution (10h)

**Goal:** Know what changed in each version and why it matters for backend engineering.

Topics in order:
1. `java-8-features.md` — Streams, lambdas, Optional, Date/Time API, default methods
2. `java-9-to-11-features.md` — Modules, var, HTTP client, String methods
3. `java-12-to-16-features.md` — Switch expressions, records, text blocks, pattern matching instanceof
4. `java-17-features.md` — Sealed classes, enhanced switch, strong encapsulation
5. `java-18-to-20-features.md` — Foreign Function API (preview), structured concurrency (preview)
6. `java-21-features.md` — Virtual threads (stable), sequenced collections, pattern matching switch

---

## Phase 7 — Performance and Debugging (20h)

**Goal:** Identify and fix performance problems in production JVM applications.

Topics in order:
1. `profiling-tools.md` — JMH, async-profiler, VisualVM, JFR
2. `gc-tuning.md` — Reading GC logs, selecting GC algorithm, heap sizing
3. `memory-leak-detection.md` — Heap dump analysis, MAT, common leak patterns
4. `cpu-profiling.md` — Hot paths, flame graphs, JIT deoptimization
5. `jvm-flags-reference.md` — Diagnostic and tuning flags
6. `benchmarking.md` — JMH setup, measurement pitfalls, warm-up
7. `debugging-production.md` — jstack, jmap, jstat, flight recorder

**Practical:** Complete `labs/performance/` labs 01–04

---

## Phase 8 — Production Java (15h)

**Goal:** Write Java applications that are observable, resilient and maintainable in production.

Topics in order:
1. `logging-best-practices.md` — SLF4J, Logback, structured logging, MDC
2. `configuration-management.md` — Externalized config, environment-specific configuration
3. `resilience-patterns.md` — Circuit breaker, retry, timeout, bulkhead
4. `health-and-readiness.md` — Actuator endpoints, liveness vs readiness probes
5. `metrics-and-tracing.md` — Micrometer, Prometheus, distributed tracing
6. `security-fundamentals.md` — Secure coding, input validation, dependency scanning
7. `shutdown-and-lifecycle.md` — Graceful shutdown, signal handling, shutdown hooks

---

## Phase 9 — Spring Integration (15h)

**Goal:** Understand Spring internals well enough to debug it and use it correctly.

Topics in order:
1. `spring-core-internals.md` — IoC container, BeanFactory, ApplicationContext, bean lifecycle
2. `spring-aop.md` — Proxy-based AOP, @Aspect, pointcuts, advice types
3. `spring-data-jpa-internals.md` — Repository proxy, query derivation, N+1 patterns
4. `spring-async-and-events.md` — @Async, ApplicationEventPublisher, @TransactionalEventListener
5. `spring-security-internals.md` — Filter chain, SecurityContext, authentication vs authorization
6. `spring-testing.md` — @SpringBootTest, MockMvc, Testcontainers, test slices

---

## Phase 10 — Engineering Patterns (10h)

**Goal:** Recognize and apply patterns correctly, knowing their trade-offs.

Topics in order:
1. `creational-patterns.md` — Builder, Factory, Singleton (thread-safe), Prototype
2. `structural-patterns.md` — Adapter, Decorator, Proxy, Composite
3. `behavioral-patterns.md` — Strategy, Observer, Command, Template Method, Chain of Responsibility
4. `architectural-patterns.md` — Layered architecture, hexagonal architecture, CQRS
5. `anti-patterns.md` — God class, anemic domain model, premature optimization, overengineering

---

## Capstone Projects (40h)

| Project | Primary Focus |
|---------|--------------|
| `01-library-system` | Core Java, Collections, File I/O |
| `02-task-scheduler` | Concurrency, CompletableFuture, Executors |
| `03-stream-pipeline` | Functional Java, Streams, Optional |
| `04-jvm-analyzer` | Reflection, Class loading, Bytecode |
| `05-production-service` | Spring, Monitoring, Resilience |

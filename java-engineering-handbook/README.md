# Java Engineering Handbook

A production-oriented internal engineering reference for Java Backend Developers targeting Senior and Staff-level roles.

This is not a textbook. It is a technical knowledge base structured the way experienced engineering teams maintain internal documentation — concise, implementation-focused, and directly applicable to real backend systems.

---

## Who This Is For

- Java Backend Developers who already work with Spring Boot, JPA, REST APIs and databases.
- Developers preparing for Senior Backend Engineer interviews and system design discussions.
- Engineers who want to understand Java internals, not just APIs.

---

## How to Use This Handbook

- Follow the [ROADMAP.md](ROADMAP.md) for a structured learning path.
- Track your progress in [PROGRESS.md](PROGRESS.md).
- Use the [GLOSSARY.md](GLOSSARY.md) for quick term lookups.
- Use the [VERSION-MATRIX.md](VERSION-MATRIX.md) when evaluating Java version features.
- Use `labs/` for hands-on coding exercises.
- Use `projects/` for capstone implementations.

---

## Module Index

| Module | Topic | Files |
|--------|-------|-------|
| [01-core-java](01-core-java/README.md) | JVM, OOP, Memory, Generics, I/O | 11 |
| [02-collections](02-collections/README.md) | List, Map, Set internals, Comparators | 7 |
| [03-functional-java](03-functional-java/README.md) | Lambdas, Streams, Optional, Functional interfaces | 7 |
| [04-concurrency](04-concurrency/README.md) | Threads, Executors, Locks, Concurrent collections, Virtual Threads | 11 |
| [05-jvm-internals](05-jvm-internals/README.md) | Bytecode, GC, JIT, Class loading, Memory model | 7 |
| [06-java-versions](06-java-versions/README.md) | Java 8–21 feature evolution | 6 |
| [07-performance-and-debugging](07-performance-and-debugging/README.md) | Profiling, GC tuning, Memory leaks, JVM flags | 7 |
| [08-production-java](08-production-java/README.md) | Logging, Health checks, Resilience, Configuration | 7 |
| [09-spring-integration](09-spring-integration/README.md) | Spring internals, beans, async, events, testing | 6 |
| [10-engineering-patterns](10-engineering-patterns/README.md) | Design patterns, anti-patterns, architectural decisions | 5 |

---

## Development Environment

| Tool | Version | Notes |
|------|---------|-------|
| JDK | 17 (LTS) | Default for all code in this handbook |
| JDK | 21 (LTS) | Used for virtual threads and sequenced collections |
| Maven | 3.9+ | Build tool |
| IntelliJ IDEA | 2024+ | Recommended IDE |
| Docker | 24+ | For integration labs |

Install JDK 17 and JDK 21 side by side. Use JAVA_HOME switching or IntelliJ's SDK configuration to run specific examples.

---

## Documentation Format

Every major concept follows this 8-section structure:

1. **Overview** — What it is.
2. **Why It Matters** — Engineering problem it solves.
3. **Internal Working** — Actual execution and implementation detail.
4. **Code Implementation** — Complete, runnable Java examples.
5. **Engineering Decisions** — When to use, when not to, trade-offs.
6. **Common Problems** — Real bugs and failure patterns.
7. **Production Perspective** — How it applies in backend systems.
8. **Related Topics** — Links to connected documentation.

---

## Labs and Projects

```
labs/
  collections/     → HashMap, TreeMap, LinkedList exercises
  concurrency/     → Thread, lock, executor exercises
  jvm/             → Bytecode inspection, GC analysis
  performance/     → Profiling, optimization exercises

projects/
  01-library-system/      → Core Java, Collections, File I/O
  02-task-scheduler/      → Concurrency, Executors, CompletableFuture
  03-stream-pipeline/     → Functional Java, Streams, Optional
  04-jvm-analyzer/        → JVM internals, reflection, bytecode
  05-production-service/  → Spring integration, monitoring, resilience
```

# Java Version Matrix

Feature availability, LTS status, and JVM changes across Java 8–21.

> **Preview features** are not production-ready. They may change or be removed. Never use `--enable-preview` in production without accepting that risk.

---

## LTS and Release Summary

| Version | Release | LTS | Oracle EOL | OpenJDK Active | Type |
|---------|---------|-----|-----------|---------------|------|
| Java 8 | Mar 2014 | Yes | Dec 2030 | Maintained | LTS |
| Java 9 | Sep 2017 | No | Mar 2018 | Ended | Feature |
| Java 10 | Mar 2018 | No | Sep 2018 | Ended | Feature |
| Java 11 | Sep 2018 | Yes | Sep 2026 | Maintained | LTS |
| Java 12 | Mar 2019 | No | Sep 2019 | Ended | Feature |
| Java 13 | Sep 2019 | No | Mar 2020 | Ended | Feature |
| Java 14 | Mar 2020 | No | Sep 2020 | Ended | Feature |
| Java 15 | Sep 2020 | No | Mar 2021 | Ended | Feature |
| Java 16 | Mar 2021 | No | Sep 2021 | Ended | Feature |
| Java 17 | Sep 2021 | Yes | Sep 2029 | Maintained | LTS ✓ |
| Java 18 | Mar 2022 | No | Sep 2022 | Ended | Feature |
| Java 19 | Sep 2022 | No | Mar 2023 | Ended | Feature |
| Java 20 | Mar 2023 | No | Sep 2023 | Ended | Feature |
| Java 21 | Sep 2023 | Yes | Sep 2031 | Maintained | LTS ✓ |

**Use Java 17 or Java 21 for all new projects.** Never start a new project on Java 11 or earlier unless forced by legacy constraints.

---

## Feature Matrix

| Feature | Introduced | Finalized | Notes |
|---------|-----------|----------|-------|
| Lambda expressions | Java 8 | Java 8 | — |
| Stream API | Java 8 | Java 8 | Parallel streams via ForkJoinPool |
| Optional | Java 8 | Java 8 | — |
| Default methods in interfaces | Java 8 | Java 8 | — |
| java.time (Date/Time API) | Java 8 | Java 8 | Replaces Calendar and Date |
| CompletableFuture | Java 8 | Java 8 | — |
| Nashorn JavaScript engine | Java 8 | Removed in Java 15 | Do not use |
| Module system (JPMS) | Java 9 | Java 9 | Rarely used in app code |
| `var` (local variable type inference) | Java 10 | Java 10 | For local variables only |
| HTTP Client (new) | Java 9 (incubator) | Java 11 | Replaces HttpURLConnection |
| `String.isBlank()`, `strip()`, `lines()`, `repeat()` | Java 11 | Java 11 | — |
| `Files.readString()`, `Files.writeString()` | Java 11 | Java 11 | — |
| Switch expressions | Java 14 (preview: 12,13) | Java 14 | Returns a value |
| Text blocks | Java 15 (preview: 13,14) | Java 15 | Multi-line string literals |
| Records | Java 16 (preview: 14,15) | Java 16 | Immutable data carriers |
| `instanceof` pattern matching | Java 16 (preview: 14,15) | Java 16 | Eliminates explicit casts |
| Sealed classes | Java 17 (preview: 15,16) | Java 17 | Restricts class hierarchies |
| Strong encapsulation of JDK internals | Java 17 | Java 17 | `--add-opens` often needed |
| Pattern matching for switch | Java 21 (preview: 17–20) | Java 21 | Full pattern switch |
| Virtual threads (Project Loom) | Java 21 (preview: 19,20) | Java 21 | Lightweight threads |
| Sequenced Collections | Java 21 | Java 21 | SequencedCollection, SequencedMap |
| Structured concurrency | Java 21 (preview) | — | Still preview in Java 21 |
| Foreign Function & Memory API | Java 22 (preview: 19–21) | Java 22 | Not in Java 21 stable |
| String Templates | Java 21 (preview) | Withdrawn | Dropped; do not use |

---

## JVM Changes by Version

| Version | GC Changes | Memory Changes | JIT Changes |
|---------|-----------|---------------|------------|
| Java 8 | G1 GC production-ready | PermGen → Metaspace | Tiered compilation default |
| Java 9 | — | Compact strings (Latin-1 optimization) | — |
| Java 11 | ZGC experimental | — | — |
| Java 12 | Shenandoah experimental | — | — |
| Java 14 | ZGC production on Linux | — | — |
| Java 15 | ZGC and Shenandoah production (Linux, macOS, Windows) | — | — |
| Java 16 | ZGC concurrent thread-stack processing | — | — |
| Java 17 | — | — | — |
| Java 21 | Generational ZGC (experimental) | — | — |

---

## Deprecations and Removals

| Feature | Deprecated | Removed | Replacement |
|---------|-----------|---------|------------|
| `Thread.stop()`, `Thread.suspend()` | Java 1.2 | Java 20 | Cooperative cancellation via interrupt |
| Nashorn JavaScript engine | Java 11 | Java 15 | GraalVM |
| Applet API | Java 9 | Java 17 | — |
| Security Manager | Java 17 | Java 21 | — |
| `RMI Activation` | Java 15 | Java 17 | — |
| `finalize()` method | Java 9 | Java 18 (NOP) | Cleaners, try-with-resources |

---

## Practical Migration Notes

**Java 8 → Java 17**
- `--add-opens` needed for frameworks using reflection on JDK internals (Hibernate, Spring before 5.3)
- PermGen no longer exists; Metaspace is unbounded by default — set `-XX:MaxMetaspaceSize`
- Serialization filters introduced for security
- Unsafe field access is restricted

**Java 17 → Java 21**
- Virtual threads available without `--enable-preview`
- `SequencedCollection` interface added — `getFirst()`, `getLast()`, `reversed()`
- Pattern matching switch finalized
- `String.indexOf(String, int, int)` added
- `Thread.ofVirtual()` and `Thread.ofPlatform()` builder API available

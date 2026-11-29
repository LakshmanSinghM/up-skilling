# Feature Index — Java 8 to Java 25

Complete version-wise checklist of every significant feature. Use for interview revision and version lookup.

---

## Java 8 (March 2014) — LTS

| Feature | Category | Status |
|---------|----------|--------|
| Lambda Expressions | Language | Final |
| Functional Interfaces (`@FunctionalInterface`) | Language | Final |
| Method References (4 types) | Language | Final |
| Default Methods in Interfaces | Language | Final |
| Static Methods in Interfaces | Language | Final |
| Repeatable Annotations | Language | Final |
| Type Annotations | Language | Final |
| Stream API | Collections/Functional | Final |
| Collectors (groupingBy, partitioning, joining, teeing) | Collections | Final |
| Primitive Streams (IntStream, LongStream, DoubleStream) | Collections | Final |
| `Optional<T>` | Library | Final |
| `java.time` Date/Time API (JSR 310) | Library | Final |
| `Map.computeIfAbsent()`, `merge()`, `getOrDefault()` | Collections | Final |
| `Comparator.comparing()`, `thenComparing()` | Collections | Final |
| `CompletableFuture` | Concurrency | Final |
| `StampedLock` | Concurrency | Final |
| `Base64` API | Library | Final |
| `StringJoiner` | Library | Final |
| `Files.lines()`, `Files.walk()`, `Files.list()` | I/O | Final |
| `Arrays.parallelSort()` | Library | Final |
| HashMap internal treeification (bin → red-black tree) | JVM/Internal | Final |
| PermGen removed → Metaspace | JVM/GC | Final |
| `forEach` on `Iterable` and `Map` | Collections | Final |

---

## Java 9 (September 2017)

| Feature | Category | Status |
|---------|----------|--------|
| Module System (JPMS) | Language/JVM | Final |
| JShell (REPL) | Tooling | Final |
| Private Methods in Interfaces | Language | Final |
| `List.of()`, `Set.of()`, `Map.of()` (Immutable Factories) | Collections | Final |
| `Stream.takeWhile()`, `dropWhile()` | Streams | Final |
| `Stream.iterate()` with predicate | Streams | Final |
| `Stream.ofNullable()` | Streams | Final |
| `Optional.ifPresentOrElse()`, `or()`, `stream()` | Library | Final |
| HTTP/2 Client | Library | Incubator |
| Process API (`ProcessHandle`) | Library | Final |
| Stack-Walking API (`StackWalker`) | Library | Final |
| `Flow` API (Reactive Streams interfaces) | Concurrency | Final |
| Multi-Release JAR Files | Tooling | Final |
| `VarHandle` | Concurrency | Final |
| Compact Strings (Latin-1 optimization) | JVM | Final |
| G1 becomes default GC | JVM/GC | Final |
| Unified JVM Logging (`-Xlog`) | JVM | Final |
| `@Deprecated(since, forRemoval)` | Language | Final |

---

## Java 10 (March 2018)

| Feature | Category | Status |
|---------|----------|--------|
| `var` (Local Variable Type Inference) | Language | Final |
| `List.copyOf()`, `Set.copyOf()`, `Map.copyOf()` | Collections | Final |
| `Collectors.toUnmodifiableList/Set/Map()` | Streams | Final |
| `Optional.orElseThrow()` (no-arg) | Library | Final |
| Parallel Full GC for G1 | JVM/GC | Final |
| Application Class-Data Sharing (AppCDS) | JVM | Final |
| Thread-Local Handshakes | JVM | Final |
| Heap on Alternative Memory Devices (`-XX:AllocateHeapAt`) | JVM | Final |
| Time-Based Release Versioning | JVM | Final |

---

## Java 11 (September 2018) — LTS

| Feature | Category | Status |
|---------|----------|--------|
| `var` in lambda parameters | Language | Final |
| HTTP Client (Standard) | Library | Final |
| Launch Single-File Programs (`java Hello.java`) | Tooling | Final |
| `String.isBlank()`, `strip()`, `lines()`, `repeat()` | Library | Final |
| `Files.readString()`, `Files.writeString()` | I/O | Final |
| `Path.of()` | I/O | Final |
| `Predicate.not()` | Functional | Final |
| `Optional.isEmpty()` | Library | Final |
| `Collection.toArray(IntFunction)` | Collections | Final |
| Nest-Based Access Control | JVM | Final |
| ZGC (Experimental) | JVM/GC | Experimental |
| Epsilon GC (No-Op) | JVM/GC | Final |
| Flight Recorder open-sourced | JVM/Tooling | Final |
| ChaCha20-Poly1305 Cipher | Security | Final |
| Java EE / CORBA modules removed | Removed | — |

---

## Java 12 (March 2019)

| Feature | Category | Status |
|---------|----------|--------|
| Switch Expressions | Language | Preview |
| `String.indent()` | Library | Final |
| `String.transform()` | Library | Final |
| `Collectors.teeing()` | Streams | Final |
| `Files.mismatch()` | I/O | Final |
| `CompactNumberFormat` | Library | Final |
| Shenandoah GC | JVM/GC | Experimental |
| G1: Abortable Mixed Collections | JVM/GC | Final |
| G1: Return Unused Memory | JVM/GC | Final |

---

## Java 13 (September 2019)

| Feature | Category | Status |
|---------|----------|--------|
| Switch Expressions with `yield` | Language | Preview 2 |
| Text Blocks | Language | Preview |
| Reimplemented Socket API | JVM | Final |
| Dynamic CDS Archives | JVM | Final |
| ZGC: Uncommit Unused Memory | JVM/GC | Final |

---

## Java 14 (March 2020)

| Feature | Category | Status |
|---------|----------|--------|
| Switch Expressions | Language | **Final** |
| Records | Language | Preview |
| Pattern Matching for `instanceof` | Language | Preview |
| Text Blocks | Language | Preview 2 |
| Helpful NullPointerExceptions | JVM | Final |
| JFR Event Streaming | JVM/Tooling | Final |
| NUMA-Aware G1 Memory Allocation | JVM/GC | Final |
| CMS GC removed | Removed | — |

---

## Java 15 (September 2020)

| Feature | Category | Status |
|---------|----------|--------|
| Text Blocks | Language | **Final** |
| Sealed Classes | Language | Preview |
| Records | Language | Preview 2 |
| Pattern Matching for `instanceof` | Language | Preview 2 |
| Hidden Classes | JVM | Final |
| ZGC production-ready | JVM/GC | Final |
| Shenandoah GC production-ready | JVM/GC | Final |
| Biased Locking deprecated | JVM | Deprecated |
| EdDSA (Ed25519, Ed448) | Security | Final |
| Nashorn JS Engine removed | Removed | — |

---

## Java 16 (March 2021)

| Feature | Category | Status |
|---------|----------|--------|
| Records | Language | **Final** |
| Pattern Matching for `instanceof` | Language | **Final** |
| Sealed Classes | Language | Preview 2 |
| `Stream.toList()` | Streams | Final |
| Vector API | Library | Incubator |
| Foreign Linker API | Library | Incubator |
| Foreign-Memory Access API | Library | Incubator |
| Unix-Domain Socket Channels | Networking | Final |
| Packaging Tool (`jpackage`) | Tooling | Final |
| Strongly Encapsulate JDK Internals | JVM | Final |

---

## Java 17 (September 2021) — LTS

| Feature | Category | Status |
|---------|----------|--------|
| Sealed Classes | Language | **Final** |
| Pattern Matching for switch | Language | Preview |
| Enhanced Pseudo-Random Number Generators (`RandomGenerator`) | Library | Final |
| Restore Strict Floating-Point Semantics (`strictfp` noop) | Language | Final |
| Strongly Encapsulate Internals (full enforcement) | JVM | Final |
| New macOS Metal Rendering Pipeline | JVM | Final |
| macOS/AArch64 (Apple Silicon) Port | JVM | Final |
| Applet API removed | Removed | — |
| RMI Activation removed | Removed | — |
| AOT/JIT Compiler (Graal) removed from JDK | Removed | — |

---

## Java 18 (March 2022)

| Feature | Category | Status |
|---------|----------|--------|
| UTF-8 as Default Charset | JVM | Final |
| Simple Web Server (`jwebserver`) | Tooling | Final |
| Code Snippets in Javadoc (`@snippet`) | Tooling | Final |
| Reimplemented Core Reflection (MethodHandles) | JVM | Final |
| Internet-Address Resolution SPI | Networking | Final |
| Pattern Matching for switch | Language | Preview 2 |
| Finalization deprecated for removal | Deprecated | — |
| FFM API | Library | Incubator 2 |

---

## Java 19 (September 2022)

| Feature | Category | Status |
|---------|----------|--------|
| Virtual Threads | Concurrency | Preview |
| Structured Concurrency | Concurrency | Incubator |
| Record Patterns | Language | Preview |
| Pattern Matching for switch | Language | Preview 3 |
| FFM API | Library | Preview |
| Linux/RISC-V Port | JVM | Final |

---

## Java 20 (March 2023)

| Feature | Category | Status |
|---------|----------|--------|
| Virtual Threads | Concurrency | Preview 2 |
| Structured Concurrency | Concurrency | Incubator 2 |
| Scoped Values | Concurrency | Incubator |
| Record Patterns | Language | Preview 2 |
| Pattern Matching for switch | Language | Preview 4 |
| FFM API | Library | Preview 2 |

---

## Java 21 (September 2023) — LTS

| Feature | Category | Status |
|---------|----------|--------|
| Virtual Threads | Concurrency | **Final** |
| Structured Concurrency | Concurrency | Preview |
| Scoped Values | Concurrency | Preview |
| Record Patterns | Language | **Final** |
| Pattern Matching for switch | Language | **Final** |
| Sequenced Collections (`SequencedCollection`, `SequencedMap`) | Collections | Final |
| Unnamed Patterns and Variables (`_`) | Language | Preview |
| Unnamed Classes / Instance Main | Language | Preview |
| String Templates | Language | Preview (later withdrawn) |
| Generational ZGC | JVM/GC | Experimental |
| Biased Locking removed | Removed | — |

---

## Java 22 (March 2024)

| Feature | Category | Status |
|---------|----------|--------|
| FFM (Foreign Function & Memory) API | Library | **Final** |
| Unnamed Variables and Patterns (`_`) | Language | **Final** |
| Stream Gatherers | Streams | Preview |
| Launch Multi-File Source Programs | Tooling | Final |
| Statements before `super()` | Language | Preview |
| Region Pinning for G1 | JVM/GC | Final |
| Structured Concurrency | Concurrency | Preview 2 |
| Scoped Values | Concurrency | Preview 2 |

---

## Java 23 (September 2024)

| Feature | Category | Status |
|---------|----------|--------|
| Generational ZGC Default | JVM/GC | **Final** |
| Markdown Javadoc (`///`) | Tooling | Final |
| Primitive Types in Patterns | Language | Preview |
| Module Import Declarations | Language | Preview |
| Stream Gatherers | Streams | Preview 2 |
| Flexible Constructor Bodies | Language | Preview 2 |
| Implicitly Declared Classes / Main | Language | Preview 3 |
| Structured Concurrency | Concurrency | Preview 3 |
| Scoped Values | Concurrency | Preview 3 |
| `sun.misc.Unsafe` memory methods deprecated | Deprecated | — |
| String Templates withdrawn | Withdrawn | — |
| Windows 32-bit x86 removed | Removed | — |

---

## Java 24 (March 2025)

| Feature | Category | Status |
|---------|----------|--------|
| Stream Gatherers | Streams | **Final** |
| Scoped Values | Concurrency | **Final** |
| Structured Concurrency | Concurrency | **Final** |
| Virtual Thread Pinning Fix (synchronized) | Concurrency | Final |
| Simple Source Files / Instance Main | Language | **Final** |
| Primitive Types in Patterns | Language | Preview 2 |
| Module Import Declarations | Language | Preview 2 |
| Flexible Constructor Bodies | Language | Preview 2 |
| AOT Class Loading and Linking | JVM | Final |
| Compact Object Headers | JVM | Experimental |
| Non-Generational ZGC removed | Removed | — |
| Security Manager removed | Removed | — |
| `sun.misc.Unsafe` memory methods removed | Removed | — |

---

## Java 25 (September 2025) — LTS (Expected)

| Feature | Category | Expected Status |
|---------|----------|----------------|
| Primitive Types in Patterns | Language | Expected Final |
| Flexible Constructor Bodies | Language | Expected Final |
| Module Import Declarations | Language | Expected Final |
| Value Classes (Project Valhalla) | Language | Possible Preview |
| Vector API | Library | Possible Final |
| Further AOT/startup improvements | JVM | Expected |

---

## Quick Lookup: "When was X introduced?"

| Feature | Introduced | Finalized |
|---------|-----------|----------|
| Lambdas | Java 8 | Java 8 |
| Streams | Java 8 | Java 8 |
| `var` | Java 10 | Java 10 |
| HTTP Client | Java 9 (incubator) | Java 11 |
| Switch Expressions | Java 12 (preview) | Java 14 |
| Text Blocks | Java 13 (preview) | Java 15 |
| Records | Java 14 (preview) | Java 16 |
| `instanceof` Pattern | Java 14 (preview) | Java 16 |
| `Stream.toList()` | Java 16 | Java 16 |
| Sealed Classes | Java 15 (preview) | Java 17 |
| Virtual Threads | Java 19 (preview) | Java 21 |
| Sequenced Collections | Java 21 | Java 21 |
| Pattern switch | Java 17 (preview) | Java 21 |
| Record Patterns | Java 19 (preview) | Java 21 |
| FFM API | Java 14 (incubator) | Java 22 |
| Unnamed Variables `_` | Java 21 (preview) | Java 22 |
| Stream Gatherers | Java 22 (preview) | Java 24 |
| Scoped Values | Java 20 (incubator) | Java 24 |
| Structured Concurrency | Java 19 (incubator) | Java 24 |

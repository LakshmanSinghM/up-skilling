# Java Version Comparison

Side-by-side comparison of key differences between Java versions. Use for upgrade planning and interview preparation.

---

## LTS Version Comparison

| Capability | Java 8 | Java 11 | Java 17 | Java 21 | Java 25 (expected) |
|-----------|--------|---------|---------|---------|-------------------|
| Lambdas / Streams | ✅ | ✅ | ✅ | ✅ | ✅ |
| `var` | ❌ | ✅ | ✅ | ✅ | ✅ |
| Records | ❌ | ❌ | ✅ (16) | ✅ | ✅ |
| Sealed Classes | ❌ | ❌ | ✅ | ✅ | ✅ |
| Text Blocks | ❌ | ❌ | ✅ (15) | ✅ | ✅ |
| Switch Expressions | ❌ | ❌ | ✅ (14) | ✅ | ✅ |
| Pattern `instanceof` | ❌ | ❌ | ✅ (16) | ✅ | ✅ |
| Pattern switch | ❌ | ❌ | Preview | ✅ | ✅ |
| Virtual Threads | ❌ | ❌ | ❌ | ✅ | ✅ |
| Sequenced Collections | ❌ | ❌ | ❌ | ✅ | ✅ |
| Record Patterns | ❌ | ❌ | ❌ | ✅ | ✅ |
| Scoped Values | ❌ | ❌ | ❌ | Preview | ✅ |
| Structured Concurrency | ❌ | ❌ | ❌ | Preview | ✅ |
| Stream Gatherers | ❌ | ❌ | ❌ | ❌ | ✅ (24) |
| FFM API | ❌ | ❌ | ❌ | ❌ | ✅ (22) |
| HTTP Client | ❌ | ✅ | ✅ | ✅ | ✅ |
| PermGen | ✅ | ❌ | ❌ | ❌ | ❌ |
| Metaspace | ❌ | ✅ | ✅ | ✅ | ✅ |
| G1 (default GC) | ❌ | ✅ (9) | ✅ | ✅ | ✅ |
| ZGC (production) | ❌ | Exp. | ✅ (15) | ✅ | ✅ |
| Security Manager | ✅ | ✅ | Deprecated | Deprecated | ❌ |
| Nashorn JS Engine | ✅ | Deprecated | ❌ | ❌ | ❌ |
| Java EE Modules | ✅ | ❌ | ❌ | ❌ | ❌ |
| AppCDS | ❌ | ✅ (10) | ✅ | ✅ | ✅ |
| `jpackage` | ❌ | ❌ | ✅ (16) | ✅ | ✅ |

---

## Java 8 vs Java 11

| Aspect | Java 8 | Java 11 |
|--------|--------|---------|
| `var` keyword | ❌ | ✅ |
| HTTP Client | `HttpURLConnection` (verbose) | New `HttpClient` (clean, async, HTTP/2) |
| String methods | trim(), split() | + isBlank(), strip(), lines(), repeat() |
| File I/O | Files.readAllBytes() | + readString(), writeString() |
| Run single file | Compile then run | `java Hello.java` directly |
| Nashorn JS | Available | Deprecated (removed in 15) |
| Java EE APIs | Available | Removed (javax.xml.bind, etc.) |
| GC | Parallel GC default | G1 default |
| Flight Recorder | Commercial only | Open-source (free) |
| PermGen | Exists | No (Metaspace since Java 8) |

---

## Java 11 vs Java 17

| Aspect | Java 11 | Java 17 |
|--------|---------|---------|
| Records | ❌ | ✅ |
| Sealed Classes | ❌ | ✅ |
| Text Blocks | ❌ | ✅ |
| Switch Expressions | ❌ | ✅ |
| Pattern `instanceof` | ❌ | ✅ |
| `Stream.toList()` | ❌ | ✅ |
| `--illegal-access` | Allowed (warning) | REMOVED |
| Apple Silicon (ARM64) | Via Rosetta only | Native JDK |
| Applet API | Deprecated | Removed |
| RMI Activation | Available | Removed |
| RandomGenerator API | ❌ | ✅ |
| ZGC | Experimental | Production-ready |
| Shenandoah GC | Experimental | Production-ready |
| Spring Boot minimum | Spring Boot 2.1+ | Spring Boot 3.x |

**Migration blockers Java 11 → 17:**
- Remove `--illegal-access` flags
- Update frameworks that use JDK internal APIs (Hibernate 5.4+, Spring 5.3+, Lombok 1.18.20+)
- Fix any `sun.misc.Unsafe` usage in third-party libraries

---

## Java 17 vs Java 21

| Aspect | Java 17 | Java 21 |
|--------|---------|---------|
| Virtual Threads | ❌ | ✅ |
| Pattern switch | Preview | ✅ Final |
| Record Patterns | ❌ | ✅ |
| Sequenced Collections | ❌ | ✅ |
| Structured Concurrency | ❌ | Preview |
| Scoped Values | ❌ | Preview |
| Generational ZGC | ❌ | Experimental |
| Unnamed Variables `_` | ❌ | Preview |
| Biased Locking | Deprecated | Removed |
| `getFirst()`, `getLast()` on List | ❌ | ✅ |

**Key reason to migrate to Java 21:** Virtual Threads. For any service doing I/O-bound work (database, HTTP, file), switching to `Executors.newVirtualThreadPerTaskExecutor()` can dramatically improve throughput with no code changes.

---

## Concurrency Evolution

| Feature | Java 8 | Java 11 | Java 17 | Java 21 | Java 24 |
|---------|--------|---------|---------|---------|---------|
| `CompletableFuture` | ✅ | ✅ | ✅ | ✅ | ✅ |
| `StampedLock` | ✅ | ✅ | ✅ | ✅ | ✅ |
| Virtual Threads | ❌ | ❌ | ❌ | ✅ | ✅ |
| Virtual Thread pinning fix | ❌ | ❌ | ❌ | ❌ | ✅ |
| `StructuredTaskScope` | ❌ | ❌ | ❌ | Preview | ✅ |
| `ScopedValue` | ❌ | ❌ | ❌ | Preview | ✅ |
| `ThreadLocal` | ✅ (use) | ✅ | ✅ | Avoid with VT | Use ScopedValue |

---

## GC Algorithm Comparison

| GC | Default Since | Pause | Throughput | Best For |
|----|--------------|-------|-----------|---------|
| Serial GC | Java 1 | Long | Low | Single-core, tiny heap |
| Parallel GC | Java 1 (default through 8) | Long | High | Batch, high throughput |
| CMS | Java 4 | Short | Medium | Was removed in Java 14 |
| G1 | Java 9 (default) | Moderate | High | Most production apps |
| ZGC | Java 11 (exp) → 15 (prod) | Sub-ms | High | Low-latency APIs |
| Shenandoah | Java 12 (exp) → 15 (prod) | Sub-ms | Medium | Low-latency |
| Epsilon | Java 11 | No GC | Allocate-only | Performance testing |

---

## Pattern Matching Evolution

| Feature | First Preview | Final | Example |
|---------|-------------|-------|---------|
| `instanceof` Pattern | Java 14 | Java 16 | `if (obj instanceof String s)` |
| Record Patterns | Java 19 | Java 21 | `if (obj instanceof Point(int x, int y))` |
| Pattern switch | Java 17 | Java 21 | `switch(obj) { case Integer i -> ... }` |
| Primitive Patterns | Java 23 | Java 25? | `if (obj instanceof int i)` |

---

## String Handling Comparison

| Operation | Java 8 | Java 11+ | Java 15+ |
|-----------|--------|---------|---------|
| Multi-line string | String + \n | Same | Text block `"""` |
| Blank check | `s.trim().isEmpty()` | `s.isBlank()` | `s.isBlank()` |
| Trim whitespace | `s.trim()` | `s.strip()` (Unicode-aware) | `s.strip()` |
| Split on lines | `s.split("\n")` | `s.lines()` stream | `s.lines()` stream |
| Repeat string | Custom loop | `s.repeat(n)` | `s.repeat(n)` |

---

## Collection Factory Methods Timeline

| Method | Java Version | Returns | Null-safe |
|--------|-------------|---------|----------|
| `Arrays.asList()` | Java 1.2 | Fixed-size mutable list | Yes (can contain null) |
| `Collections.unmodifiableList()` | Java 2 | Unmodifiable view | Yes |
| `List.of()` | Java 9 | Immutable list | No (NPE on null) |
| `List.copyOf()` | Java 10 | Immutable copy | No |
| `stream.toList()` | Java 16 | Unmodifiable list | No |

---

## Spring Boot — Java Version Compatibility

| Spring Boot | Minimum Java | Recommended Java |
|-------------|-------------|-----------------|
| 2.x | Java 8 | Java 11 or 17 |
| 3.x | Java 17 | Java 17 or 21 |
| 4.x (future) | Java 25? | Java 25 |

---

## Key Interview Comparison Questions

**Q: What is the difference between `var`, `val`, and `final`?**
- `var` infers the type at compile time (Java 10, local variables only). Still statically typed.
- `val` does not exist in Java — it is Kotlin syntax.
- `final` prevents reassignment after initialization.

**Q: What's the difference between `ThreadLocal` and `ScopedValue`?**
- `ThreadLocal`: mutable, unbounded lifetime, copied to child threads (InheritableThreadLocal), expensive with virtual threads.
- `ScopedValue`: immutable within scope, bounded lifetime (until scope exits), efficiently shared with virtual threads via `StructuredTaskScope`.

**Q: What's the difference between `List.of()` and `List.copyOf()`?**
- `List.of("a","b")`: creates an immutable list with the given elements. Fast.
- `List.copyOf(existingList)`: creates an immutable snapshot of an existing collection. The source can change without affecting the copy.

**Q: What's the difference between `Stream.toList()` and `Collectors.toList()`?**
- `Collectors.toList()`: returns a mutable `ArrayList`. (Guaranteed by contract in Java 16+)
- `Stream.toList()`: returns an unmodifiable list (Java 16+). Shorter. Use by default.

**Q: What's the difference between virtual threads and platform threads?**
- Platform thread: 1:1 with OS thread. Thousands are expensive (stack memory, OS overhead).
- Virtual thread: M:N mapped to carrier OS threads. Millions are cheap. Blocking unmounts from carrier. Best for I/O-bound tasks.

# Java 21 Features (LTS)

## 1. Overview
Java 21 (September 2023, LTS) is a watershed LTS release finalizing **Virtual Threads** (JEP 444), **Pattern Matching for `switch`** (JEP 441), **Record Patterns** (JEP 440), and **Sequenced Collections** (JEP 431), alongside experimental **Generational ZGC** (JEP 439) and preview **Structured Concurrency** / **Scoped Values**.

## 2. Why It Matters
Virtual threads scale blocking I/O workloads dramatically without reactive code rewrites; pattern matching + sealed types bring algebraic exhaustiveness to Java; Sequenced Collections unify `getFirst()`/`getLast()`/`reversed()`.

## 3. Internal Working
- **Virtual Threads:** Scheduled as continuations on a `ForkJoinPool` of carrier OS threads; blocking JDK I/O unmounts the stack chunk onto the heap (watch out for `synchronized` pinning on Java 21!).
- **Pattern Matching `switch`:** Supports type patterns, `when` guards, `null` case handling, and compile-time exhaustiveness checks over `sealed` hierarchies.
- **Generational ZGC (`-XX:+UseZGC -XX:+ZGenerational`):** Separates young/old heaps for higher throughput while keeping sub-millisecond pauses (made default in Java 23).

## 4. Code Implementation
```java
package com.example.versions;

import java.util.*;
import java.util.concurrent.Executors;

public class Java21FeaturesDemo {
    sealed interface Result permits Ok, Err {}
    record Ok(String data) implements Result {}
    record Err(int code, String msg) implements Result {}

    static String handle(Result r) {
        return switch (r) {
            case Ok(var data) when !data.isBlank() -> "DATA: " + data;
            case Ok _                              -> "EMPTY_OK";
            case Err(int code, var msg)            -> "ERR " + code + ": " + msg;
        };
    }

    public static void main(String[] args) {
        // Sequenced Collections (Java 21)
        SequencedCollection<String> items = new ArrayList<>(List.of("first", "middle", "last"));
        System.out.println(items.getFirst() + " / " + items.getLast());
        System.out.println(items.reversed()); // live reversed view

        // Virtual Threads Executor
        try (var exec = Executors.newVirtualThreadPerTaskExecutor()) {
            exec.submit(() -> System.out.println(handle(new Ok("ready"))));
        }
    }
}
```
*(Note: unnamed pattern `_` in `case Ok _` became preview in 21 and final in Java 22; in strict Java 21 without `--enable-preview`, use `case Ok(var ignored)`.)*

## 5. Engineering Decisions
- **Target Java 21 LTS** for all new Spring Boot 3.2+ microservices.
- Note carefully: **`StructuredTaskScope` and `ScopedValue` are Preview in Java 21** (finalized in Java 24)—do not depend on them in production without `--enable-preview`. Similarly, **String Templates (JEP 430)** from Java 21 preview were later **withdrawn** and must not be used.

## 6. Common Problems
- Enabling virtual threads (`spring.threads.virtual.enabled=true`) with older JDBC drivers or heavy `synchronized` I/O wrappers causes carrier thread pinning on Java 21.
- Pooling virtual threads instead of creating one per task.

## 7. Production Perspective
- Biased locking flags (`-XX:+UseBiasedLocking`) were completely removed in Java 21—remove legacy JVM flags before upgrading.

## 8. Related Topics
- [Module 04 — Virtual Threads](../04-concurrency/virtual-threads.md)
- [VERSION-MATRIX.md](../VERSION-MATRIX.md)

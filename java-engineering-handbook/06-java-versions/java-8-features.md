# Java 8 Features (LTS)

## 1. Overview
Java 8 (March 2014, LTS) introduced functional programming (`Lambda`, `Stream`, `Optional`), `CompletableFuture`, `java.time` (JSR-310), interface `default`/`static` methods, and replaced PermGen with Metaspace.

## 2. Why It Matters
Java 8 established the modern API baseline. Legacy codebases migrating off Java 8 must verify `java.time`, Metaspace sizing (`-XX:MaxMetaspaceSize`), and Nashorn/Java EE removals in later JDKs.

## 3. Internal Working
- Lambdas compile via `invokedynamic` + `LambdaMetafactory` (no per-call inner class allocations for stateless lambdas).
- `HashMap` introduced Red-Black tree bins (`TREEIFY_THRESHOLD = 8`) to bound worst-case bucket lookup to $O(\log N)$.
- **Metaspace** moved class metadata out of the JVM heap into native OS memory.

## 4. Code Implementation
```java
package com.example.versions;

import java.time.*;
import java.util.*;
import java.util.stream.Collectors;

public class Java8SummaryDemo {
    public static void main(String[] args) {
        Instant now = Instant.now();
        ZonedDateTime ist = now.atZone(ZoneId.of("Asia/Kolkata"));
        System.out.println("IST: " + ist);

        List<String> tags = List.of("java", "spring", "java");
        Map<String, Long> freq = tags.stream()
                .collect(Collectors.groupingBy(s -> s, Collectors.counting()));
        System.out.println(freq);
    }
}
```

## 5. Engineering Decisions
- Prefer `java.time` (`Instant`, `LocalDate`, `ZonedDateTime`) exclusively over mutable legacy `Date`/`Calendar`/`SimpleDateFormat`.
- Always cap `-XX:MaxMetaspaceSize` in production containers.

## 6. Common Problems
- Sharing `SimpleDateFormat` across threads causes silent date corruption—replace with thread-safe `DateTimeFormatter`.
- Using `parallelStream()` inside web request threads starves `ForkJoinPool.commonPool()`.

## 7. Production Perspective
- Java 8 is legacy-maintenance only; migrate active services to Java 17 or 21 LTS (Spring Boot 3 requires Java 17+).

## 8. Related Topics
- [Module 03 — Functional Java](../03-functional-java/README.md)
- [java-9-to-11-features.md](java-9-to-11-features.md)

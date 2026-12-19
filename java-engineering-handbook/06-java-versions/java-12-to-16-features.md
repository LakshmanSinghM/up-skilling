# Java 12 to 16 Features

## 1. Overview
Java 12–16 delivered huge developer-ergonomics upgrades: **Switch Expressions** (final in 14), **Helpful NullPointerExceptions** (final in 14, default in 15), **Text Blocks** (final in 15), **ZGC & Shenandoah** production-ready (15), **Records**, **Pattern Matching for `instanceof`**, and **`Stream.toList()`** (final in 16).

## 2. Why It Matters
Records and Text Blocks cut boilerplate across DTOs, SQL/JSON strings, and Kafka events. ZGC gave Java sub-millisecond GC pauses.

## 3. Internal Working
- **Records (`record Foo(int x)`):** Compile to `final class Foo extends java.lang.Record` with `private final` fields, canonical constructor, accessors, and `invokedynamic` (`ObjectMethods.bootstrap`) for `equals`/`hashCode`/`toString`.
- **Hidden Classes (Java 15, JEP 371):** Non-discoverable classes used by frameworks/lambdas that can be garbage-collected independently.
- **Helpful NPEs (JEP 358):** Bytecode-level analysis reconstructs the exact null expression (`Cannot invoke "Address.getCity()" because ... is null`).

## 4. Code Implementation
```java
package com.example.versions;

import java.util.List;

public class Java16FeaturesDemo {
    public record Money(long cents, String currency) {
        public Money { // compact constructor
            if (cents < 0) throw new IllegalArgumentException("Negative amount");
            currency = currency.toUpperCase();
        }
    }

    public static String formatEvent(Object event, String day) {
        String label = switch (day) {
            case "SAT", "SUN" -> "WEEKEND";
            default -> {
                yield "WEEKDAY:" + day;
            }
        };

        if (event instanceof Money m && m.cents() > 0) {
            return """
                   {"day":"%s","cents":%d,"currency":"%s"}
                   """.formatted(label, m.cents(), m.currency()).strip();
        }
        return "{}";
    }

    public static void main(String[] args) {
        List<Money> items = List.of(new Money(500, "usd")).stream().toList(); // Java 16 Stream.toList()
        System.out.println(formatEvent(items.get(0), "MON"));
    }
}
```

## 5. Engineering Decisions
- **Use `record` for:** REST API DTOs, Kafka event payloads, cache keys, multi-value returns.
- **Do NOT use `record` for:** JPA `@Entity` classes (Hibernate requires mutable state/no-arg constructors/proxies).

## 6. Common Problems
- Assuming `stream.toList()` returns a mutable `ArrayList`—it returns an **unmodifiable** list (and allows `null` elements, unlike `List.of()`).
- Expecting Jackson < 2.12 or older serialization tools to support `record`s cleanly.

## 7. Production Perspective
- `Collectors.teeing()` (Java 12) lets backend aggregations compute two metrics (`sum` + `count` or `min` + `max`) in a single stream pass.

## 8. Related Topics
- [java-17-features.md](java-17-features.md)
- [java-21-features.md](java-21-features.md)

# Creational Patterns

## 1. Overview
Creational patterns decouple object construction from usage: **Builder** handles multi-field immutable objects, **Factory/Registry** maps keys to implementations, and **Singleton** guarantees one shared instance safely across threads.

## 2. Why It Matters
Double-checked locking without `volatile` breaks under the Java Memory Model, while telescoping constructors (`new Order(a, b, null, null, true, false)`) cause silent argument-order bugs.

## 3. Code Implementation
```java
package com.example.patterns;

import java.util.*;

// 1. Thread-Safe Singleton (Initialization-on-demand holder idiom — lazy + lock-free!)
final class ConfigRegistry {
    private ConfigRegistry() {}
    private static class Holder {
        private static final ConfigRegistry INSTANCE = new ConfigRegistry();
    }
    public static ConfigRegistry getInstance() { return Holder.INSTANCE; }
}

// Or even safer (serialization & reflection proof): Enum Singleton
enum IdGenerator {
    INSTANCE;
    private final java.util.concurrent.atomic.AtomicLong seq = new java.util.concurrent.atomic.AtomicLong();
    public long nextId() { return seq.incrementAndGet(); }
}

// 2. Immutable Builder backed by Java 17 Record
record HttpCallSpec(String url, int timeoutMs, Map<String, String> headers) {
    HttpCallSpec {
        Objects.requireNonNull(url);
        if (timeoutMs <= 0) throw new IllegalArgumentException("timeoutMs > 0");
        headers = Map.copyOf(headers);
    }

    static Builder builder(String url) { return new Builder(url); }

    static final class Builder {
        private final String url;
        private int timeoutMs = 2000;
        private final Map<String, String> headers = new HashMap<>();

        private Builder(String url) { this.url = url; }
        public Builder timeoutMs(int ms) { this.timeoutMs = ms; return this; }
        public Builder header(String k, String v) { this.headers.put(k, v); return this; }
        public HttpCallSpec build() { return new HttpCallSpec(url, timeoutMs, headers); }
    }
}
```

## 4. Engineering Decisions
- In Spring applications, let the IoC container manage singletons (`@Service`/`@Component`) instead of hand-rolling static `getInstance()` globals (which make unit testing harder).
- Use **`enum` Singleton** for rare non-Spring global utilities, and **Builder** whenever a DTO/value object has 4+ parameters or optional fields.

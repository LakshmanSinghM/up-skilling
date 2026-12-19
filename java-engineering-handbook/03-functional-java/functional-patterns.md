# Functional Patterns in Backend Java

## 1. Overview

Beyond Streams, functional interfaces let you replace verbose GoF boilerplate (Strategy, Decorator, Template Method, Execute-Around) with lightweight function composition, lazy pipelines, and declarative validation chains.

---

## 2. Why It Matters

Writing 6 small classes for simple pricing strategies or resource-management templates adds ceremony without value. Higher-order functions (`Function.andThen`, `Predicate.and`, `UnaryOperator` chains) make business rules composable and trivial to unit test.

---

## 3. Internal Working

Functions in Java are first-class values only via functional interfaces. Composition builds chained wrappers (`f.andThen(g)` returns `(T x) -> g.apply(f.apply(x))`), while Execute-Around passes a `Consumer<Resource>`/`Function<Resource, R>` into a lifecycle-managed wrapper that guarantees setup and cleanup (`try-with-resources`, locking, metrics timing).

---

## 4. Code Implementation

```java
package com.example.functional;

import java.util.*;
import java.util.concurrent.locks.Lock;
import java.util.function.*;

public class FunctionalPatternsDemo {

    // 1. Lightweight Strategy Map replacing switch/if-else chains
    enum Tier { STANDARD, GOLD, PLATINUM }

    private static final Map<Tier, LongUnaryOperator> PRICING_STRATEGIES = Map.of(
        Tier.STANDARD, price -> price,
        Tier.GOLD,     price -> (long) (price * 0.90),
        Tier.PLATINUM, price -> (long) (price * 0.80)
    );

    // 2. Execute-Around Pattern (guarantees lock/timing/transaction boundary)
    static <T> T withLock(Lock lock, Supplier<T> action) {
        lock.lock();
        try {
            return action.get();
        } finally {
            lock.unlock();
        }
    }

    // 3. Composable Decorator Pipeline via UnaryOperator
    @SafeVarargs
    static <T> UnaryOperator<T> composePipeline(UnaryOperator<T>... steps) {
        return Arrays.stream(steps).reduce(UnaryOperator.identity(), (a, b) -> x -> b.apply(a.apply(x)));
    }

    public static void main(String[] args) {
        long finalPrice = PRICING_STRATEGIES.get(Tier.PLATINUM).applyAsLong(10_000);
        System.out.println("Final price: " + finalPrice); // 8000

        UnaryOperator<String> sanitizer = composePipeline(
            String::strip,
            s -> s.replaceAll("\\s+", " "),
            String::toLowerCase
        );
        System.out.println(sanitizer.apply("  Hello   Java   ")); // "hello java"
    }
}
```

---

## 5. Engineering Decisions

- **Use functional Strategy / Pipeline** when strategies are stateless single-method rules.
- **Keep classic OOP classes** when strategies require constructor-injected Spring dependencies, multiple coordinated methods, or rich internal state.

---

## 6. Common Problems

- Over-composing deep chains of anonymous lambdas (`a.compose(b).andThen(c)...`) makes stack traces hard to read when an exception fires inside step 4. Name helper methods clearly!

---

## 7. Production Perspective

- Spring's `TransactionTemplate.execute(status -> ...)`, `JdbcTemplate.query(sql, rs -> ...)`, and Micrometer's `Timer.record(() -> ...)` are all textbook Execute-Around functional patterns used daily in production Java.

---

## 8. Related Topics

- [functional-interfaces.md](functional-interfaces.md)
- [Module 10 — Engineering Patterns](../10-engineering-patterns/README.md)

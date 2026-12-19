# Functional Interfaces

## 1. Overview

A functional interface has **exactly one abstract method** (SAM — Single Abstract Method) and optionally any number of `default`, `static`, or `Object`-inherited methods. `@FunctionalInterface` instructs `javac` to enforce this contract. `java.util.function` provides 43 standard functional interfaces covering objects and primitives.

---

## 2. Why It Matters

Reusing standard functional interfaces (`Function`, `Predicate`, `Consumer`, `Supplier`) keeps method signatures interoperable across libraries and avoids reinventing single-method interfaces unless domain semantics demand a named contract (or checked exceptions).

---

## 3. Internal Working

- **Core 4 + Operators:**
  - `Predicate<T>`: `boolean test(T t)` — filtering/validation (`and`, `or`, `negate`)
  - `Function<T, R>`: `R apply(T t)` — mapping (`andThen`, `compose`, `identity`)
  - `Consumer<T>`: `void accept(T t)` — side effects (`andThen`)
  - `Supplier<T>`: `T get()` — lazy factories/deferred evaluation
  - `UnaryOperator<T>` extends `Function<T, T>`; `BinaryOperator<T>` extends `BiFunction<T, T, T>`
- **Primitive Specializations (`IntPredicate`, `ToLongFunction`, `IntUnaryOperator`, etc.):** Eliminate autoboxing (`int` -> `Integer`) in hot numeric loops.

---

## 4. Code Implementation

```java
package com.example.functional;

import java.util.function.*;

public class FunctionalInterfacesDemo {

    @FunctionalInterface
    interface CheckedFunction<T, R> {
        R apply(T t) throws Exception;
    }

    public static void main(String[] args) {
        Predicate<String> notBlank = s -> s != null && !s.isBlank();
        Predicate<String> isEmail  = s -> s.contains("@");
        Predicate<String> validEmail = notBlank.and(isEmail);

        Function<String, String> normalize = String::strip;
        Function<String, String> lower     = String::toLowerCase;
        Function<String, String> clean     = normalize.andThen(lower);

        System.out.println(validEmail.test("  ALICE@TEST.COM ")); // true
        System.out.println(clean.apply("  ALICE@TEST.COM "));     // "alice@test.com"

        // Primitive specialization avoids Integer allocation
        IntPredicate isEven = n -> (n & 1) == 0;
        System.out.println(isEven.test(42)); // true
    }
}
```

---

## 5. Engineering Decisions

- Use `java.util.function` interfaces for generic utilities, callbacks, and stream helpers.
- Define a custom `@FunctionalInterface` when: (a) the method throws a checked exception, (b) it takes 3+ arguments, or (c) a domain-specific name clarifies intent (`PricingRule`, `RetryPolicy`).

---

## 6. Common Problems

- **Overloading ambiguity:** Overloading `foo(Function<A, B>)` and `foo(Supplier<B>)` or `foo(Consumer<A>)` and `foo(Function<A, B>)` causes ambiguous lambda compilation errors. Name overloaded methods distinctly instead.
- **Throwing checked exceptions inside standard `Function`:** Wrap into a domain `RuntimeException` or write a small throwing-wrapper helper.

---

## 7. Production Perspective

- `Supplier<T>` is widely used for **lazy logging** or deferred fallback computation (e.g., `Objects.requireNonNull(val, () -> buildExpensiveMsg(id))`), avoiding string construction on the happy path.

---

## 8. Related Topics

- [lambdas-and-closures.md](lambdas-and-closures.md)
- [functional-patterns.md](functional-patterns.md)

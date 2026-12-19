# Optional

## 1. Overview

`Optional<T>` is a single-value container (0 or 1 element) designed explicitly for **method return types** to force callers to handle the absence of a value safely without silent `NullPointerException`s.

---

## 2. Why It Matters

Calling `.get()` blindly on an empty `Optional` simply trades `NullPointerException` for `NoSuchElementException`. Likewise, `orElse(expensiveCall())` executes `expensiveCall()` eagerly even when the `Optional` is present—a common production latency bug.

---

## 3. Internal Working

`Optional` is a final immutable wrapper holding a single `private final T value` reference and an empty singleton `EMPTY = new Optional<>(null)`. Because it is a heap-allocated object wrapper, primitive specializations `OptionalInt`, `OptionalLong`, and `OptionalDouble` exist to avoid boxing.

---

## 4. Code Implementation

```java
package com.example.functional;

import java.util.Optional;

public class OptionalDemo {
    record User(Long id, String email) {}

    static Optional<User> findUser(Long id) {
        return id == 1L ? Optional.of(new User(1L, "Alice@Example.com")) : Optional.empty();
    }

    public static void main(String[] args) {
        // Transform and fallback cleanly
        String email = findUser(1L)
                .map(User::email)
                .map(String::trim)
                .map(String::toLowerCase)
                .orElse("guest@example.com");

        // orElse vs orElseGet (CRITICAL)
        // BAD: computeFallback() ALWAYS runs even when findUser(1L) is present!
        // User u1 = findUser(1L).orElse(createGuestUserInDb());

        // GOOD: Supplier is ONLY invoked when Optional is empty
        User u2 = findUser(1L).orElseGet(() -> new User(0L, "guest@example.com"));

        // Throw domain exception when missing
        User required = findUser(1L)
                .orElseThrow(() -> new IllegalArgumentException("User not found"));

        // Java 9+: ifPresentOrElse & or() & stream()
        findUser(2L).ifPresentOrElse(
            u -> System.out.println("Found: " + u),
            () -> System.out.println("Not found")
        );
    }
}
```

---

## 5. Engineering Decisions

- **Use `Optional<T>` ONLY as a return type** for lookups that may legitimately find nothing (repositories, parsers, cache lookups).
- **Do NOT use `Optional<T>` for:**
  - Method parameters (forces callers into `Optional.of(...)` clutter; use overloading or `@Nullable`).
  - JPA Entity fields or DTO fields (`Optional` is **not `Serializable`**!).
  - Collection return types (return `List.of()` / empty `Set`, never `Optional<List<T>>`).

---

## 6. Common Problems

- **`Optional.of(nullable)`:** Throws `NullPointerException` immediately if argument is `null`; use `Optional.ofNullable(x)` when `x` may be null.
- **`orElse(dbCall())` eager evaluation:** Executes the DB/HTTP call on every cache hit! Always use `orElseGet(...)` when the fallback has side effects or allocation cost.
- **`if (opt.isPresent()) return opt.get();`:** Ugly imperative style; prefer `map`/`flatMap`/`orElseThrow`.

---

## 7. Production Perspective

- Spring Data JPA repositories natively return `Optional<Entity>` (`findById`, `findByEmail`). Pair directly with `.orElseThrow(() -> new ResourceNotFoundException(...))` in service classes so controllers never deal with nulls.

---

## 8. Related Topics

- [stream-api.md](stream-api.md) (`Optional::stream` with `flatMap`)
- [Module 01 — Exception Handling](../01-core-java/exception-handling.md)

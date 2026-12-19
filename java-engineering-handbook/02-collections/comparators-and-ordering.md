# Comparators and Ordering

## 1. Overview

`Comparable<T>` defines a class's **natural ordering** via `compareTo(T other)`. `Comparator<T>` defines **external/custom ordering** strategies via `compare(T a, T b)` and fluent Java 8+ combinators (`comparing`, `thenComparing`, `reversed`, `nullsFirst`).

---

## 2. Why It Matters

Integer subtraction (`a - b`) inside comparators overflows silently near `Integer.MIN_VALUE`/`MAX_VALUE`. Violation of strict weak ordering (transitivity/antisymmetry) causes `Arrays.sort()` / `Collections.sort()` to throw `IllegalArgumentException: Comparison method violates its general contract` inside Timsort.

---

## 3. Internal Working

- **Contract (`sgn(compare(a, b))`):** Must return negative (`a < b`), zero (`a == b`), or positive (`a > b`); must satisfy antisymmetry (`sgn(a,b) == -sgn(b,a)`) and transitivity.
- **Timsort (Object sorting):** Hybrid merge sort + insertion sort. Exploits already-sorted "runs" in real-world datasets ($O(N)$ best case, $O(N \log N)$ worst case) and is **stable** (preserves relative order of equal keys).

---

## 4. Code Implementation

```java
package com.example.collections;

import java.util.*;

public class OrderingDemo {
    record Invoice(String id, String customer, long amountCents, Date dueDate) implements Comparable<Invoice> {
        @Override
        public int compareTo(Invoice o) {
            return Long.compare(this.amountCents, o.amountCents); // NEVER subtract!
        }
    }

    public static void main(String[] args) {
        List<Invoice> invoices = new ArrayList<>(List.of(
            new Invoice("INV-2", "Bob", 5000, null),
            new Invoice("INV-1", "Alice", 5000, null),
            new Invoice("INV-3", null, 9000, null)
        ));

        // Null-safe multi-key sort: amount DESC, then customer ASC (nulls last), then id ASC
        Comparator<Invoice> byPriority = Comparator
                .comparingLong(Invoice::amountCents).reversed()
                .thenComparing(Invoice::customer, Comparator.nullsLast(Comparator.naturalOrder()))
                .thenComparing(Invoice::id);

        invoices.sort(byPriority);
        invoices.forEach(System.out::println);
    }
}
```

---

## 5. Engineering Decisions

- **Use primitive extractors (`comparingInt`, `comparingLong`, `comparingDouble`):** Avoids autoboxing overhead in large sorts compared to `Comparator.comparing(Foo::getInt)`.
- **Use `Comparable`:** Only when a type has one obvious natural order (e.g., `Money`, `LocalDate`, `Version`). Otherwise supply `Comparator`s at call sites.

---

## 6. Common Problems

- **Overflow bug:** `return a.id - b.id;` overflows when `a.id = -2_000_000_000` and `b.id = 2_000_000_000`. Always use `Integer.compare(a, b)` or `Long.compare(a, b)`.
- **Returning non-zero for equal values or violating transitivity:** Triggers `TimSort` `IllegalArgumentException` in production when input size exceeds 32 elements.
- **Forgetting `nullsFirst` / `nullsLast`:** `Comparator.naturalOrder()` throws `NullPointerException` on `null` fields.

---

## 7. Production Perspective

- In `TreeSet`/`TreeMap`, ensure the `Comparator` matches `equals()` ("consistent with equals") or document clearly, as `SortedMap`/`SortedSet` use `compare()` for key equality.

---

## 8. Related Topics

- [set-internals.md](set-internals.md)
- [Module 01 — Arrays and Algorithms](../01-core-java/arrays-and-algorithms.md)

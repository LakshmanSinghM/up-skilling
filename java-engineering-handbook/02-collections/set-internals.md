# Set Internals

## 1. Overview

`Set<E>` guarantees uniqueness (no duplicate elements per `equals()`). Internally, `HashSet`, `LinkedHashSet`, and `TreeSet` are thin wrappers around `HashMap`, `LinkedHashMap`, and `TreeMap`, storing elements as keys mapped to a shared dummy `Object` constant (`PRESENT`).

---

## 2. Why It Matters

Because `HashSet` is literally a `HashMap`, every `equals()`/`hashCode()` rule applies. Similarly, `TreeSet` checks equality via `compareTo()`/`Comparator`, not `equals()`—causing subtle surprises when `compareTo` isn't consistent with `equals`.

---

## 3. Internal Working

- **`HashSet`:** Backed by `HashMap<E, Object>`. `add(e)` calls `map.put(e, PRESENT) == null`. Allows one `null` element. $O(1)$ average lookup.
- **`LinkedHashSet`:** Backed by `LinkedHashMap<E, Object>`. Preserves insertion order with $O(1)$ lookup.
- **`TreeSet`:** Backed by `TreeMap<E, Object>`. Red-Black tree ordering ($O(\log N)$). Disallows `null` when using natural ordering.
- **`EnumSet`:** Does **not** wrap a Map. Uses a compact bit vector (`long` bitmask in `RegularEnumSet` for ≤ 64 constants, `long[]` in `JumboEnumSet`). $O(1)$ bitwise operations, tiny memory footprint.

---

## 4. Code Implementation

```java
package com.example.collections;

import java.util.*;

public class SetInternalsDemo {
    enum Permission { READ, WRITE, DELETE, ADMIN }

    public static void main(String[] args) {
        // Bitmask-backed EnumSet — zero boxing/Node allocation
        Set<Permission> perms = EnumSet.of(Permission.READ, Permission.WRITE);
        System.out.println(perms.contains(Permission.READ)); // true (single bitwise AND)

        // TreeSet uses compareTo(), NOT equals() for uniqueness!
        // BigDecimal("2.0").compareTo(new BigDecimal("2.00")) == 0 -> treated as duplicate in TreeSet
        Set<java.math.BigDecimal> tree = new TreeSet<>();
        tree.add(new java.math.BigDecimal("2.0"));
        tree.add(new java.math.BigDecimal("2.00"));
        System.out.println("TreeSet size: " + tree.size()); // 1!

        Set<java.math.BigDecimal> hash = new HashSet<>();
        hash.add(new java.math.BigDecimal("2.0"));
        hash.add(new java.math.BigDecimal("2.00"));
        System.out.println("HashSet size: " + hash.size()); // 2! (different scale in equals)
    }
}
```

---

## 5. Engineering Decisions

- **Use `HashSet`:** Fast deduplication and membership checks (`allowedIds.contains(id)`).
- **Use `LinkedHashSet`:** Deduplicate while preserving original order (e.g., removing duplicate tags from user input).
- **Use `EnumSet`:** Always use for enum sets (roles, flags, permissions). Never `HashSet<MyEnum>`.
- **Use `TreeSet`:** Sorted unique elements and range operations (`headSet`, `tailSet`, `ceiling`, `floor`).

---

## 6. Common Problems

- **`TreeSet` vs `HashSet` with `BigDecimal`:** `TreeSet` treats `2.0` and `2.00` as equal (`compareTo == 0`), while `HashSet` treats them as distinct (`equals` checks scale).
- **JPA `@OneToMany` with `Set`:** Hibernate uses `PersistentSet` (backed by `HashMap`). If `Entity.hashCode()` depends on database-generated `@Id`, adding an unsaved entity (`id=null`) to a `Set` and then persisting it (`id=42`) breaks the hash bucket!

---

## 7. Production Perspective

- Converting a `List<Long>` of 50k IDs to a `HashSet<Long>` before filtering another stream reduces matching time from seconds ($O(N \times M)$) to milliseconds ($O(N + M)$).
- For concurrent sets without locking, use `ConcurrentHashMap.newKeySet()` (Java 8+); avoid `Collections.synchronizedSet` under contention.

---

## 8. Related Topics

- [map-internals.md](map-internals.md)
- [comparators-and-ordering.md](comparators-and-ordering.md)

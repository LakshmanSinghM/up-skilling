# Collections Utility & Immutable Collections

## 1. Overview

The `Collections` class and Java 9–21 factory/copy APIs provide unmodifiable views, defensive immutable snapshots, thread-safe wrappers, and sequenced accessors (`getFirst()`, `getLast()`, `reversed()`). Choosing between a **live unmodifiable view** and a **true immutable snapshot** prevents subtle state-leak bugs.

---

## 2. Why It Matters

Returning a mutable internal `List` from a getter exposes domain state to external callers. Wrapping with `Collections.unmodifiableList(list)` still allows mutations if the original reference changes, whereas `List.copyOf()` / `List.of()` guarantees true structural immutability.

---

## 3. Internal Working

- **`Collections.unmodifiableList(list)`:** Returns a thin wrapper delegating reads to `list` and throwing `UnsupportedOperationException` on writes. Mutations to the underlying `list` **are visible** through the wrapper!
- **`List.of(...)` / `Set.of(...)` / `Map.of(...)` (Java 9+):** Specialized compact immutable classes (`ImmutableCollections$List12`, `ListN`, `MapN`) that store elements in fields or flat arrays (open-addressed probing for `Set`/`Map`) with zero wrapper overhead. **Reject `null` elements/keys/values.**
- **`List.copyOf(coll)` (Java 10+):** If `coll` is already an unmodifiable `ImmutableCollections` instance, returns `coll` in $O(1)$ without copying! Otherwise creates a defensive immutable copy.
- **`SequencedCollection` / `SequencedMap` (Java 21+):** Standardizes `getFirst()`, `getLast()`, `addFirst()`, `addLast()`, `reversed()` across `List`, `Deque`, `LinkedHashSet`, `LinkedHashMap`, and `TreeSet`/`TreeMap`.

---

## 4. Code Implementation

```java
package com.example.collections;

import java.util.*;

public class CollectionsUtilityDemo {
    public static void main(String[] args) {
        List<String> internal = new ArrayList<>(List.of("READ", "WRITE"));

        // View vs Snapshot
        List<String> view     = Collections.unmodifiableList(internal);
        List<String> snapshot = List.copyOf(internal);

        internal.add("ADMIN");
        System.out.println("View:     " + view);     // [READ, WRITE, ADMIN] — mutated!
        System.out.println("Snapshot: " + snapshot); // [READ, WRITE] — isolated

        // Java 9+ immutable factories (prohibit nulls!)
        Map<String, Integer> statusCodes = Map.of("OK", 200, "NOT_FOUND", 404);
        Map<String, Integer> largeMap = Map.ofEntries(
            Map.entry("A", 1),
            Map.entry("B", 2)
        );

        // Empty constants (zero allocation)
        List<String> empty = Collections.emptyList(); // or List.of()
    }
}
```

---

## 5. Engineering Decisions

- **Expose immutable snapshots (`List.copyOf` / `List.of`)** in DTOs, domain value objects, and public getters.
- **Avoid `Collections.synchronizedMap` / `synchronizedList`:** They take a coarse mutex on every operation and still require external `synchronized(list)` blocks during iteration. Use `ConcurrentHashMap` or `CopyOnWriteArrayList`.
- **Use `List.of()` / `Map.of()`** for static lookup tables and constants.

---

## 6. Common Problems

- **Passing `null` into `List.of()` or `List.copyOf()`:** Throws `NullPointerException` (unlike `Arrays.asList(null)`).
- **Duplicate keys in `Set.of("a", "a")` or `Map.of("k", 1, "k", 2)`:** Throws `IllegalArgumentException` immediately at construction time.
- **Forgetting `unmodifiableList` is shallow:** Even `List.copyOf(users)` does not make `User` objects immutable if `User` itself has setters.

---

## 7. Production Perspective

- In `record Order(String id, List<LineItem> items)`, always enforce `items = List.copyOf(items);` inside the compact constructor so callers cannot mutate the caller's list after constructing the record.

---

## 8. Related Topics

- [collections-overview.md](collections-overview.md)
- [Module 06 — Java 21 Features](../06-java-versions/java-21-features.md) (Sequenced Collections)

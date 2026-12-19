# List Internals

## 1. Overview

`ArrayList` is a dynamically resizing array; `LinkedList` is a doubly-linked list implementing both `List` and `Deque`. In modern backend systems, `ArrayList` outperforms `LinkedList` in almost every workload due to CPU cache locality and lower allocation overhead.

---

## 2. Why It Matters

Choosing `LinkedList` for "fast middle insertions" is a classic performance myth: finding the middle takes $O(N)$ traversal, and pointer chasing misses CPU L1/L2 caches. Knowing `ArrayList` growth mechanics also prevents unnecessary GC churn during bulk loads.

---

## 3. Internal Working

### `ArrayList`
- Backed by `transient Object[] elementData`.
- **Lazy initialization (Java 8+):** `new ArrayList<>()` starts with an empty shared array (`DEFAULTCAPACITY_EMPTY_ELEMENTDATA`) and allocates capacity `10` only on the first `add()`.
- **Resizing (`grow()`):** New capacity = `oldCapacity + (oldCapacity >> 1)` (**1.5x growth**). Elements are copied via `Arrays.copyOf()` (`System.arraycopy`).
- `remove(int index)` shifts all subsequent elements left by 1 via `System.arraycopy` ($O(N)$) and nulls the last slot to prevent memory leaks.

### `LinkedList`
- Doubly-linked `Node<E>` objects (`item`, `next`, `prev`) with `first` and `last` pointers.
- Each element allocates an extra `Node` object (~24–32 bytes overhead on 64-bit JVM with compressed oops) scattered across the heap, hurting CPU cache prefetching.

---

## 4. Code Implementation

```java
package com.example.collections;

import java.util.*;

public class ListInternalsDemo {
    public static void main(String[] args) {
        // Pre-sizing prevents repeated 1.5x array copies (e.g. 10 -> 15 -> 22 -> 33 ...)
        int expectedSize = 10_000;
        List<String> preSized = new ArrayList<>(expectedSize);
        for (int i = 0; i < expectedSize; i++) {
            preSized.add("item-" + i);
        }

        // SubList returns a LIVE VIEW backed by the original list — structural changes to original invalidate view
        List<String> slice = preSized.subList(0, 5);
        System.out.println(slice.size()); // 5

        // Thread-safe read-heavy alternative: CopyOnWriteArrayList
        // Every write copies the entire backing array; reads are lock-free on volatile array ref.
        List<String> listeners = new java.util.concurrent.CopyOnWriteArrayList<>();
        listeners.add("audit-listener");
    }
}
```

---

## 5. Engineering Decisions

- **Use `ArrayList`:** Default choice for ordered collections, DTO lists, JPA query results. Pre-size with `new ArrayList<>(n)` when `n` is known.
- **Avoid `LinkedList`:** Use `ArrayDeque` for queues/stacks and `ArrayList` for lists. `LinkedList` is virtually obsolete except when needing a nullable `Deque` or constant-time removal via an already-positioned `ListIterator`.
- **Use `CopyOnWriteArrayList`:** Only when reads vastly outnumber writes (e.g., event listener registries, config observers), since every `add()`/`set()` copies the full array.

---

## 6. Common Problems

- **`Arrays.asList()` trap:** Returns a fixed-size list backed by the array—`set()` works, but `add()`/`remove()` throw `UnsupportedOperationException`.
- **`list.subList()` memory leak:** Holding a tiny `subList` keeps the entire original large array alive in memory unless copied via `new ArrayList<>(list.subList(...))`.
- **`remove(int)` vs `remove(Object)` on `List<Integer>`:** `list.remove(1)` removes **index 1**; `list.remove(Integer.valueOf(1))` removes value `1`.

---

## 7. Production Perspective

- In Hibernate/JPA, avoid mapping large `@OneToMany` associations as `List` with `@OrderColumn` unless ordering matters—inserting at index 0 triggers multiple `UPDATE` statements; `Set` or unindexed `List` avoids index maintenance.
- Avoid `Vector` and `Stack` (legacy Java 1.0 synchronized classes); use `ArrayList` or `ArrayDeque`.

---

## 8. Related Topics

- [collections-overview.md](collections-overview.md)
- [queue-and-deque.md](queue-and-deque.md)
- [Module 01 — Arrays and Algorithms](../01-core-java/arrays-and-algorithms.md)

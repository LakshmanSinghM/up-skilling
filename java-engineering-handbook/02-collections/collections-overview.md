# Collections Overview

## 1. Overview

The Java Collections Framework (JCF) splits into two root hierarchies: `Collection<E>` (sequences/groups of elements: `List`, `Set`, `Queue`, `Deque`) and `Map<K, V>` (key-value associations). Understanding interface contracts, iterator fail-fast behavior, and Big-O complexity drives every data structure choice in backend services.

---

## 2. Why It Matters

Picking the wrong collection (`LinkedList` for random reads, `ArrayList` for `contains()` lookups on 100k items, `HashMap` across concurrent threads) degrades service latency and causes `ConcurrentModificationException` or infinite loops in production.

---

## 3. Internal Working

### Hierarchy
```text
Iterable<E>
 └── Collection<E>
      ├── List<E>   (ArrayList, LinkedList, CopyOnWriteArrayList)
      ├── Set<E>    (HashSet, LinkedHashSet, EnumSet)
      │    └── SortedSet<E> -> NavigableSet<E> (TreeSet, ConcurrentSkipListSet)
      └── Queue<E>  (PriorityQueue, BlockingQueue...)
           └── Deque<E> (ArrayDeque, LinkedList)

Map<K,V> (separate hierarchy — does NOT extend Collection)
 ├── HashMap, LinkedHashMap, WeakHashMap, IdentityHashMap, EnumMap
 ├── SortedMap -> NavigableMap (TreeMap, ConcurrentSkipListMap)
 └── ConcurrentMap (ConcurrentHashMap)
```

### Fail-Fast vs Fail-Safe Iterators
- **Fail-fast** (`ArrayList`, `HashMap`, `HashSet`): Maintain an internal `modCount` counter. Every structural modification (`add`, `remove`) increments `modCount`. The `Iterator` caches `expectedModCount` on creation and throws `ConcurrentModificationException` if `modCount != expectedModCount` during iteration. Note: fail-fast is best-effort for bug detection, not a thread-safety guarantee.
- **Fail-safe / Weakly Consistent** (`CopyOnWriteArrayList`, `ConcurrentHashMap`): Iterate over a snapshot or tolerate concurrent modifications without throwing `ConcurrentModificationException`.

---

## 4. Code Implementation

```java
package com.example.collections;

import java.util.*;

public class IteratorSafetyDemo {
    public static void main(String[] args) {
        List<String> statuses = new ArrayList<>(List.of("PENDING", "FAILED", "PAID", "FAILED"));

        // WRONG: mutating list directly inside enhanced for-loop throws ConcurrentModificationException
        // for (String s : statuses) { if ("FAILED".equals(s)) statuses.remove(s); }

        // CORRECT 1: Iterator.remove() updates expectedModCount safely
        Iterator<String> it = statuses.iterator();
        while (it.hasNext()) {
            if ("FAILED".equals(it.next())) {
                it.remove();
            }
        }

        // CORRECT 2 (Java 8+): removeIf() — faster on ArrayList (single pass shift)
        statuses.removeIf("PENDING"::equals);
        System.out.println(statuses); // [PAID]
    }
}
```

---

## 5. Engineering Decisions

| Collection | Get / Lookup | Insert (End / Middle) | Memory Overhead | Thread-Safe |
|------------|--------------|------------------------|-----------------|-------------|
| `ArrayList` | O(1) by index | O(1) amortized / O(n) | Low (backing `Object[]`) | No |
| `LinkedList` | O(n) | O(1) at ends / O(n) middle | High (24-byte `Node` per element) | No |
| `HashMap` | O(1) avg / O(log n) worst | O(1) avg | Medium (`Node` + bucket array) | No |
| `TreeMap` | O(log n) | O(log n) | Medium (`Entry` + parent/left/right) | No |
| `ArrayDeque` | O(1) ends only | O(1) amortized | Low (circular `Object[]`) | No |
| `ConcurrentHashMap` | O(1) avg | O(1) avg | Medium | Yes (lock-free reads, CAS/bin-locks) |

---

## 6. Common Problems

- **Removing during `for-each`:** Always use `removeIf()` or `Iterator.remove()`.
- **Using `List.contains()` in a loop ($O(N^2)$):** Convert lookup lists to a `HashSet` first ($O(N)$ total).
- **Expecting `Map` to extend `Collection`:** Use `map.entrySet()`, `map.keySet()`, or `map.values()` to stream or iterate.

---

## 7. Production Perspective

- `Collection.removeIf()` on `ArrayList` runs in $O(N)$ using a bitset and single-pass compaction, whereas repeated `Iterator.remove()` is $O(N^2)$ because each removal shifts trailing elements.
- Prefer interface types (`List`, `Set`, `Map`) in method signatures and fields, never concrete implementations (`ArrayList`, `HashMap`).

---

## 8. Related Topics

- [list-internals.md](list-internals.md)
- [map-internals.md](map-internals.md)
- [Module 04 — Concurrent Collections](../04-concurrency/concurrent-collections.md)

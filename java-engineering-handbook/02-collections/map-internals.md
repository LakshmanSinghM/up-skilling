# Map Internals

## 1. Overview

`HashMap` is an open-chaining hash table backed by a power-of-two array of buckets (`Node<K,V>[]`), switching collided buckets from linked lists to red-black trees in Java 8+. `LinkedHashMap` adds a doubly-linked entry list for insertion or access order (ideal for LRU caches). `TreeMap` uses a Red-Black tree for sorted keys.

---

## 2. Why It Matters

`HashMap` is the backbone of in-memory lookups, caching, and JSON object mapping. Broken `hashCode()`/`equals()` implementations, mutable keys, or non-thread-safe concurrent writes cause silent data loss or corrupted trees.

---

## 3. Internal Working

### `HashMap` Internals (Java 8–21)
1. **Hash Perturbation:** `(key == null) ? 0 : (h = key.hashCode()) ^ (h >>> 16)`. XORing upper 16 bits into lower 16 bits reduces collisions when table size is small.
2. **Bucket Index:** `(n - 1) & hash` (fast bitwise AND because capacity `n` is always a power of 2; default initial capacity = `16`, default load factor = `0.75`, threshold = `12`).
3. **Collision Handling & Treeification:**
   - Buckets start as singly-linked `Node<K,V>` chains.
   - When a bucket reaches `TREEIFY_THRESHOLD = 8` **and** table capacity is at least `MIN_TREEIFY_CAPACITY = 64`, the chain converts to a Red-Black `TreeNode` ($O(\log N)$ worst case instead of $O(N)$).
   - If capacity < 64, it resizes instead of treeifying.
   - When shrinking below `UNTREEIFY_THRESHOLD = 6`, it converts back to a linked list.
4. **Resizing:** Doubles capacity (`n << 1`). Because `n` doubles, each node either stays at index `i` or moves to `i + oldCap` depending on one single high bit `(e.hash & oldCap) == 0`—avoiding re-hashing every key!

### `LinkedHashMap`, `TreeMap`, `WeakHashMap`, `EnumMap`
- **`LinkedHashMap(cap, 0.75f, true)`:** Setting `accessOrder = true` moves accessed entries to the tail—override `removeEldestEntry()` for an $O(1)$ LRU cache.
- **`TreeMap`:** Red-Black BST ($O(\log N)$ `get`/`put`/`ceilingKey`/`floorKey`). Disallows `null` keys under natural ordering.
- **`WeakHashMap`:** Stores keys inside `WeakReference`; entries are auto-removed once the key has no strong reference elsewhere (not thread-safe; wrap or use Caffeine for caches).
- **`EnumMap`:** Backed by a plain `Object[]` indexed by `enum.ordinal()`—fastest possible map for enum keys with zero hashing overhead.

---

## 4. Code Implementation

```java
package com.example.collections;

import java.util.*;

public class MapInternalsDemo {

    // Simple single-threaded O(1) LRU Cache via LinkedHashMap
    static class LruCache<K, V> extends LinkedHashMap<K, V> {
        private final int maxSize;

        LruCache(int maxSize) {
            super(16, 0.75f, true); // accessOrder = true
            this.maxSize = maxSize;
        }

        @Override
        protected boolean removeEldestEntry(Map.Entry<K, V> eldest) {
            return size() > maxSize;
        }
    }

    public static void main(String[] args) {
        // Pre-sizing HashMap for N entries: capacity = (int) (N / 0.75) + 1
        // Java 19+: HashMap.newHashMap(expectedSize) calculates this automatically!
        Map<String, Integer> counts = HashMap.newHashMap(100);
        counts.merge("orders", 1, Integer::sum);

        LruCache<String, String> cache = new LruCache<>(2);
        cache.put("A", "1");
        cache.put("B", "2");
        cache.get("A");      // A is now most-recently used
        cache.put("C", "3"); // B is evicted
        System.out.println(cache.keySet()); // [A, C]

        // TreeMap range lookup
        NavigableMap<Integer, String> tiers = new TreeMap<>(Map.of(0, "BRONZE", 1000, "SILVER", 5000, "GOLD"));
        System.out.println(tiers.floorEntry(2500).getValue()); // SILVER
    }
}
```

---

## 5. Engineering Decisions

- **Use `HashMap`:** General $O(1)$ lookups when order doesn't matter. Use `HashMap.newHashMap(n)` (Java 19+) to avoid resizing.
- **Use `LinkedHashMap`:** Deterministic iteration order (e.g., building ordered JSON/query params) or single-threaded LRU.
- **Use `TreeMap`:** Range queries (`subMap`, `floorEntry`, `ceilingEntry`) or sorted keys.
- **Use `EnumMap`:** Always prefer over `HashMap<MyEnum, V>`—faster and far less memory.
- **Use `ConcurrentHashMap`:** Any map shared across threads. Never share plain `HashMap` across threads even if wrapped in `Collections.synchronizedMap` for high-concurrency workloads.

---

## 6. Common Problems

- **Mutable keys:** Mutating an object's field used in `hashCode()` after `put()` strands the entry in the old bucket—`get()` and `remove()` return `null` forever, leaking memory. Always use immutable keys (`String`, `UUID`, `record`).
- **Pre-sizing trap:** `new HashMap<>(100)` with 100 entries still triggers a resize at `100 * 0.75 = 75`! Use `HashMap.newHashMap(100)` (allocates 134 -> power of 2 = 256).
- **Concurrent `HashMap` corruption:** Concurrent writes without synchronization cause lost updates (and in Java 7 caused infinite loops during resize).

---

## 7. Production Perspective

- In multi-threaded Spring services, caches or registries stored in singleton beans must use `ConcurrentHashMap` (or Caffeine), never `HashMap`.
- Jackson preserves JSON field order during deserialization into `Map` by defaulting to `LinkedHashMap`.

---

## 8. Related Topics

- [set-internals.md](set-internals.md)
- [Module 01 — OOP and Design Principles](../01-core-java/oop-and-design-principles.md) (`equals()`/`hashCode()` contract)
- [Module 04 — Concurrent Collections](../04-concurrency/concurrent-collections.md)

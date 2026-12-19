# Module 02 — Collections

Internal mechanics, time/space complexity, hashing contracts, and production usage of the Java Collections Framework (JCF).

---

## Contents

| File | Concept |
|------|---------|
| [collections-overview.md](collections-overview.md) | JCF hierarchy, `Iterable`, fail-fast vs fail-safe iterators, complexity matrix |
| [list-internals.md](list-internals.md) | `ArrayList` resizing, `LinkedList` node layout, `CopyOnWriteArrayList` |
| [map-internals.md](map-internals.md) | `HashMap` hashing/treeification, `LinkedHashMap` LRU, `TreeMap`, `WeakHashMap`, `EnumMap` |
| [set-internals.md](set-internals.md) | `HashSet`, `LinkedHashSet`, `TreeSet`, `EnumSet` |
| [queue-and-deque.md](queue-and-deque.md) | `ArrayDeque`, `PriorityQueue` binary heap, `BlockingQueue` overview |
| [comparators-and-ordering.md](comparators-and-ordering.md) | `Comparable`, `Comparator`, Timsort stability, null-safe ordering |
| [collections-utility.md](collections-utility.md) | `List.of()`, `copyOf()`, unmodifiable views vs snapshots, sequenced collections |

---

## Prerequisites

- [Module 01 — Core Java](../01-core-java/README.md) (`equals()`/`hashCode()`, generics, array internals)

## What Comes Next

- [Module 03 — Functional Java](../03-functional-java/README.md): Streams and Collectors operating on JCF structures.

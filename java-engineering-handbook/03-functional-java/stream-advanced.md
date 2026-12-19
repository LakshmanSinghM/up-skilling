# Stream Advanced: flatMap, reduce, and Collectors

## 1. Overview

`flatMap` flattens 1-to-N streams, `reduce` folds elements into a single immutable value, and `collect` performs mutable reduction using `Collector<T, A, R>` (`groupingBy`, `partitioningBy`, `toMap`, `teeing`, `collectingAndThen`, and custom collectors).

---

## 2. Why It Matters

Reporting endpoints, batch aggregators, and DTO mappers rely heavily on `groupingBy` and `toMap`. Misunderstanding `toMap` duplicate-key behavior or `reduce` identity/combiner contracts causes runtime crashes and subtle parallel bugs.

---

## 3. Internal Working

- **`Collector<T, A, R>` components:**
  1. `supplier()` -> creates mutable container `A` (e.g., `HashMap::new`)
  2. `accumulator()` -> folds `T` into `A`
  3. `combiner()` -> merges two `A` containers in parallel streams
  4. `finisher()` -> transforms `A` into final result `R` (optional `IDENTITY_FINISH`)
- **Java 24 `Stream.gather(Gatherer)`:** Extends streams with custom *intermediate* stateful ops (`windowFixed`, `windowSliding`, `scan`), complementing `Collector` (terminal).

---

## 4. Code Implementation

```java
package com.example.functional;

import java.util.*;
import java.util.stream.Collectors;

public class StreamAdvancedDemo {
    record LineItem(String sku, int qty, long priceCents) {}
    record Order(String id, String customerId, List<LineItem> items) {}

    public static void main(String[] args) {
        List<Order> orders = List.of(
            new Order("O1", "C1", List.of(new LineItem("SKU-A", 2, 500), new LineItem("SKU-B", 1, 1000))),
            new Order("O2", "C1", List.of(new LineItem("SKU-A", 1, 500))),
            new Order("O3", "C2", List.of(new LineItem("SKU-C", 3, 200)))
        );

        // 1. flatMap: flatten nested lists -> total quantity per SKU
        Map<String, Integer> qtyBySku = orders.stream()
                .flatMap(o -> o.items().stream())
                .collect(Collectors.groupingBy(
                    LineItem::sku,
                    Collectors.summingInt(LineItem::qty)
                ));
        System.out.println(qtyBySku); // {SKU-A=3, SKU-B=1, SKU-C=3}

        // 2. toMap with merge function (REQUIRED when duplicate keys are possible!)
        Map<String, Long> spendByCustomer = orders.stream()
                .collect(Collectors.toMap(
                    Order::customerId,
                    o -> o.items().stream().mapToLong(i -> i.qty() * i.priceCents()).sum(),
                    Long::sum,
                    LinkedHashMap::new
                ));
        System.out.println(spendByCustomer); // {C1=2500, C2=600}

        // 3. collectingAndThen: wrap result into unmodifiable copy
        List<String> ids = orders.stream()
                .map(Order::id)
                .collect(Collectors.collectingAndThen(Collectors.toList(), List::copyOf));
    }
}
```

---

## 5. Engineering Decisions

- **Always supply a merge function `(a, b) -> ...` to `Collectors.toMap`:** The 2-arg `toMap` throws `IllegalStateException: Duplicate key` if two elements share a key.
- **Prefer `collect` over `reduce` for mutable containers (`StringBuilder`, `List`, `Map`):** Using `reduce` with immutable list concatenation creates $O(N^2)$ copies; `collect` mutates thread-local accumulators in $O(N)$.
- **Use `partitioningBy` over `groupingBy` for boolean splits:** Produces a `Map<Boolean, List<T>>` with both `true` and `false` keys always present (never missing a key).

---

## 6. Common Problems

- **`Collectors.toMap` with `null` values:** Internally calls `Map.merge()`, which throws `NullPointerException` if the value mapper returns `null`! Use `HashMap::new` with `collect(HashMap::new, (m, e) -> m.put(k, v), HashMap::putAll)` if values can be `null`.
- **`groupingBy` on parallel streams:** Use `groupingByConcurrent` for better parallel throughput when map ordering doesn't matter.

---

## 7. Production Perspective

- `Collectors.teeing()` (Java 12+) computes two independent aggregations (e.g., `count` + `sum`, or `min` + `max`) in a single pass over large datasets without re-streaming.

---

## 8. Related Topics

- [stream-api.md](stream-api.md)
- [Module 02 — Map Internals](../02-collections/map-internals.md)

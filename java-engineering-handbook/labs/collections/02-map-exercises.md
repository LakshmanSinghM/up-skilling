# Lab 02: HashMap Collisions, Mutable Keys, and LRU Cache

- **Objective:** Reproduce the broken `equals`/`hashCode` and mutable-key bug in `HashMap`, observe bucket treeification behavior, and test `LinkedHashMap` LRU eviction.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java MapLab.java`

```java
import java.util.*;

public class MapLab {
    static class MutableKey {
        String id;
        MutableKey(String id) { this.id = id; }
        @Override public int hashCode() { return id.hashCode(); }
        @Override public boolean equals(Object o) {
            return o instanceof MutableKey k && id.equals(k.id);
        }
    }

    public static void main(String[] args) {
        // 1. Reproduce lost key due to mutation after put()
        Map<MutableKey, String> map = new HashMap<>();
        MutableKey key = new MutableKey("order-1");
        map.put(key, "PAID");
        key.id = "order-99"; // mutates hashCode while sitting inside HashMap!
        System.out.println("Lookup after mutation: " + map.get(key)); // null! Entry is orphaned!

        // 2. LRU Cache with LinkedHashMap
        Map<String, Integer> lru = new LinkedHashMap<>(16, 0.75f, true) {
            @Override protected boolean removeEldestEntry(Map.Entry<String, Integer> eldest) {
                return size() > 3;
            }
        };
        lru.put("A", 1); lru.put("B", 2); lru.put("C", 3);
        lru.get("A");      // refreshes A
        lru.put("D", 4);   // evicts B (least recently used)
        System.out.println("LRU keys remaining: " + lru.keySet()); // [C, A, D]
    }
}
```

- **How to Fix:** Always use immutable `record`s or `final` fields for map keys.

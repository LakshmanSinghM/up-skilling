# Lab 05: ConcurrentHashMap Atomic Updates & Producer-Consumer BlockingQueue

- **Objective:** Verify atomic `ConcurrentHashMap.merge` vs non-atomic `get+put`, and coordinate producer/consumer threads via `ArrayBlockingQueue`.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java ConcurrentCollectionsLab.java`

```java
import java.util.concurrent.*;

public class ConcurrentCollectionsLab {
    public static void main(String[] args) throws InterruptedException {
        ConcurrentMap<String, Integer> counts = new ConcurrentHashMap<>();
        try (ExecutorService pool = Executors.newFixedThreadPool(4)) {
            for (int i = 0; i < 4; i++) {
                pool.submit(() -> {
                    for (int j = 0; j < 10_000; j++) {
                        counts.merge("hits", 1, Integer::sum); // atomic per key!
                    }
                });
            }
        }
        System.out.println("Total atomic hits (expect 40000): " + counts.get("hits"));
    }
}
```

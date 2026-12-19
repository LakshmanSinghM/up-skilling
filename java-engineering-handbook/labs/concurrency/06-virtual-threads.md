# Lab 06: Platform Threads vs Virtual Threads (Java 21+)

- **Objective:** Spawn 20,000 concurrent blocking tasks on Virtual Threads (`Executors.newVirtualThreadPerTaskExecutor()`) and observe carrier thread sharing + pinning detection.
- **Prerequisites:** **JDK 21+**.
- **How to Run:** `java VirtualThreadLab.java` (or with `-Djdk.tracePinnedThreads=short`).

```java
import java.time.Duration;
import java.util.concurrent.*;

public class VirtualThreadLab {
    public static void main(String[] args) {
        long start = System.currentTimeMillis();
        try (ExecutorService exec = Executors.newVirtualThreadPerTaskExecutor()) {
            for (int i = 0; i < 20_000; i++) {
                exec.submit(() -> {
                    try {
                        Thread.sleep(Duration.ofMillis(200)); // unmounts carrier thread
                    } catch (InterruptedException e) {
                        Thread.currentThread().interrupt();
                    }
                });
            }
        } // AutoCloseable waits for all 20,000 virtual threads to finish!
        System.out.println("20,000 blocking tasks completed in " + (System.currentTimeMillis() - start) + " ms");
    }
}
```

- **What to Observe:** All 20,000 tasks finish in roughly ~250–500 ms using only a handful of OS carrier threads!

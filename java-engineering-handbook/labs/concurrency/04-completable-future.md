# Lab 04: CompletableFuture Composition & Timeouts

- **Objective:** Fan out concurrent service calls using a custom executor, compose results, and handle timeouts cleanly.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java CfLab.java`

```java
import java.util.concurrent.*;

public class CfLab {
    public static void main(String[] args) {
        try (ExecutorService ioPool = Executors.newFixedThreadPool(4)) {
            CompletableFuture<String> profile = CompletableFuture.supplyAsync(() -> {
                sleep(100);
                return "Profile(Alice)";
            }, ioPool);

            CompletableFuture<String> balance = CompletableFuture.supplyAsync(() -> {
                sleep(500);
                return "Balance($500)";
            }, ioPool).completeOnTimeout("Balance(CACHED)", 200, TimeUnit.MILLISECONDS);

            String combined = profile.thenCombine(balance, (p, b) -> p + " + " + b).join();
            System.out.println(combined); // Profile(Alice) + Balance(CACHED)
        }
    }

    static void sleep(long ms) {
        try { Thread.sleep(ms); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
    }
}
```

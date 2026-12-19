# Lab 03: ThreadPoolExecutor Rejection Policies & Starvation

- **Objective:** Observe `ThreadPoolExecutor` queue-before-max-threads behavior and `AbortPolicy` vs `CallerRunsPolicy` under saturation.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java ExecutorLab.java`

```java
import java.util.concurrent.*;

public class ExecutorLab {
    public static void main(String[] args) throws InterruptedException {
        // core=1, max=2, queue=2 -> max capacity in flight + queue = 4 tasks!
        ThreadPoolExecutor pool = new ThreadPoolExecutor(
                1, 2, 10, TimeUnit.SECONDS,
                new ArrayBlockingQueue<>(2),
                new ThreadPoolExecutor.AbortPolicy()
        );

        for (int i = 1; i <= 6; i++) {
            int id = i;
            try {
                pool.execute(() -> {
                    System.out.println("Task " + id + " on " + Thread.currentThread().getName());
                    try { Thread.sleep(300); } catch (InterruptedException ignored) {}
                });
            } catch (RejectedExecutionException ex) {
                System.out.println("Task " + id + " REJECTED (pool + queue saturated)");
            }
        }
        pool.shutdown();
        pool.awaitTermination(5, TimeUnit.SECONDS);
    }
}
```

- **What to Observe:** Task 1 spawns thread 1; Tasks 2–3 enter queue; Task 4 triggers max thread 2; Tasks 5–6 are rejected!

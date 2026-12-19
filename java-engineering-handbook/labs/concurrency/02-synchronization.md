# Lab 02: Race Condition, volatile Visibility, and Deadlock Reproduction

- **Objective:** Reproduce a lost-update race condition (`count++`), fix it with `AtomicInteger`/`synchronized`, and reproduce + resolve a classic AB-BA deadlock.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java SyncLab.java`

```java
import java.util.concurrent.atomic.AtomicInteger;

public class SyncLab {
    static int unsafeCount = 0;
    static final AtomicInteger safeCount = new AtomicInteger(0);

    public static void main(String[] args) throws InterruptedException {
        Runnable task = () -> {
            for (int i = 0; i < 10_000; i++) {
                unsafeCount++;             // non-atomic read-modify-write!
                safeCount.incrementAndGet();
            }
        };
        Thread t1 = new Thread(task);
        Thread t2 = new Thread(task);
        t1.start(); t2.start();
        t1.join(); t2.join();

        System.out.println("Expected: 20000 | Unsafe: " + unsafeCount + " | Safe: " + safeCount.get());
    }
}
```

- **Further Experiment:** Swap `t1` locking `(lockA -> lockB)` and `t2` locking `(lockB -> lockA)` and observe `jcmd <pid> Thread.print` reporting `"Found one Java-level deadlock"`. Fix using deterministic lock ordering!

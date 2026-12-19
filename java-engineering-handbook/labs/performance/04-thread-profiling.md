# Lab 04: Thread Contention & Deadlock Dump Analysis

- **Objective:** Reproduce lock contention and inspect `jcmd <pid> Thread.print` output to identify blocked threads vs lock owners.
- **Prerequisites:** JDK 17+.

```java
public class ThreadProfilingLab {
    private static final Object LOCK = new Object();

    public static void main(String[] args) throws InterruptedException {
        Runnable contended = () -> {
            synchronized (LOCK) {
                try { Thread.sleep(10_000); } catch (InterruptedException ignored) {}
            }
        };
        Thread holder = new Thread(contended, "lock-holder");
        Thread waiter = new Thread(contended, "lock-waiter");
        holder.start();
        Thread.sleep(100);
        waiter.start();
        Thread.sleep(100);
        System.out.println("PID=" + ProcessHandle.current().pid() + " — run: jcmd <pid> Thread.print");
        holder.join();
        waiter.join();
    }
}
```

- **What to Observe:** `lock-holder` is `TIMED_WAITING` (`sleeping`, holding `<0x...>`); `lock-waiter` is `BLOCKED (on object monitor)` waiting to lock that exact monitor ID!

# Lab 01: Thread Basics & Cooperative Interruption

- **Objective:** Observe thread states, cooperative `interrupt()` handling, and restoring the interrupt flag.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java ThreadBasicsLab.java`

```java
public class ThreadBasicsLab {
    public static void main(String[] args) throws InterruptedException {
        Thread worker = new Thread(() -> {
            while (!Thread.currentThread().isInterrupted()) {
                try {
                    System.out.println("Working on " + Thread.currentThread().getName());
                    Thread.sleep(150);
                } catch (InterruptedException e) {
                    System.out.println("Interrupted during sleep -> restoring flag and exiting");
                    Thread.currentThread().interrupt();
                }
            }
        }, "lab-worker");

        System.out.println("Before start: " + worker.getState()); // NEW
        worker.start();
        Thread.sleep(350);
        worker.interrupt();
        worker.join();
        System.out.println("After join: " + worker.getState());   // TERMINATED
    }
}
```

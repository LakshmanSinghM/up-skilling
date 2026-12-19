# Lab 03: Memory Leak Simulation & Heap Dump Capture

- **Objective:** Trigger a controlled `OutOfMemoryError` inside a small `-Xmx64m` heap, automatically capture `heap-lab.hprof`, and inspect the Dominator Tree.
- **Prerequisites:** JDK 17+, IntelliJ IDEA Profiler or Eclipse MAT.

```java
import java.util.*;

public class HeapDumpLab {
    static final List<byte[]> LEAK = new ArrayList<>();

    public static void main(String[] args) {
        try {
            while (true) {
                LEAK.add(new byte[1024 * 1024]); // 1 MB per iteration
            }
        } catch (OutOfMemoryError err) {
            System.out.println("OOM triggered at chunks=" + LEAK.size());
        }
    }
}
```

- **How to Run:**
  ```powershell
  java -Xmx64m -XX:+HeapDumpOnOutOfMemoryError -XX:HeapDumpPath=heap-lab.hprof HeapDumpLab.java
  ```
- **What to Observe:** Open `heap-lab.hprof` in IntelliJ Profiler or Eclipse MAT and confirm `HeapDumpLab.LEAK` (`ArrayList` -> `Object[]` -> `byte[]`) dominates ~90%+ of retained heap.

# Lab 02: Heap Allocation & Unified GC Log Analysis

- **Objective:** Generate controlled Young and Old Gen garbage under G1 GC and read `-Xlog:gc*` pause timestamps and evacuation metrics.
- **Prerequisites:** JDK 17+.

```java
import java.util.*;

public class GcAnalysisLab {
    public static void main(String[] args) throws InterruptedException {
        List<byte[]> longLived = new ArrayList<>();
        for (int i = 0; i < 400; i++) {
            byte[] shortLived = new byte[512 * 1024]; // 512 KB churn
            if (i % 20 == 0 && longLived.size() < 40) {
                longLived.add(shortLived); // force some survivors into Old Gen
            }
            Thread.sleep(10);
        }
        System.out.println("Retained chunks: " + longLived.size());
    }
}
```

- **How to Run:**
  ```powershell
  java -XX:+UseG1GC -Xms64m -Xmx64m -Xlog:gc*:file=gc-lab.log:time,uptime GcAnalysisLab.java
  ```
- **What to Observe:** Inspect `gc-lab.log` for `Pause Young (Normal) (G1 Evacuation Pause)` showing Eden/Survivor/Old before->after MB transitions and pause milliseconds.

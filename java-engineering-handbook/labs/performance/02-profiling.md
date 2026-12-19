# Lab 02: JFR & CPU/Allocation Profiling

- **Objective:** Capture a live Java Flight Recorder (`.jfr`) profile while running a CPU/allocation-heavy workload and analyze hot methods in JDK Mission Control (JMC) or IntelliJ.
- **Prerequisites:** JDK 17+.

```java
import java.util.*;
import java.util.regex.Pattern;

public class ProfilingTargetLab {
    public static void main(String[] args) {
        long matches = 0;
        for (int i = 0; i < 200_000; i++) {
            // Intentional anti-pattern: recompiling regex on every iteration!
            if (Pattern.matches("^order-[0-9]+$", "order-" + i)) {
                matches++;
            }
        }
        System.out.println("Matches: " + matches);
    }
}
```

- **How to Run:**
  ```powershell
  java -XX:StartFlightRecording=settings=profile,filename=regex-lab.jfr ProfilingTargetLab.java
  jfr summary regex-lab.jfr
  ```
- **How to Fix:** Hoist `private static final Pattern ORDER_PATTERN = Pattern.compile("^order-[0-9]+$");` and re-record to confirm the `Pattern.compile` hotspot disappears.

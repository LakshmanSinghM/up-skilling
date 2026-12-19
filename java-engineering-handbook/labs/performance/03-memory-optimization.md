# Lab 03: Reducing Object Allocation Churn (Primitives vs Boxed Collections)

- **Objective:** Compare memory pressure (`jstat` / JFR allocation rate) of `List<Long>` autoboxing vs primitive `long[]`.
- **Prerequisites:** JDK 17+.

```java
import java.util.*;

public class MemoryOptLab {
    public static void main(String[] args) {
        int n = 1_000_000;
        // High churn: boxes 1M Long objects (~24 MB extra heap + GC pressure)
        List<Long> boxed = new ArrayList<>(n);
        for (long i = 0; i < n; i++) boxed.add(i);

        // Zero boxing: single 8 MB contiguous long[]
        long[] primitive = new long[n];
        for (int i = 0; i < n; i++) primitive[i] = i;

        System.out.println("Boxed len=" + boxed.size() + ", Primitive len=" + primitive.length);
    }
}
```

- **How to Run:** `java -Xms128m -Xmx128m -Xlog:gc* MemoryOptLab.java` and compare Eden allocation counts when running boxed vs primitive loops.

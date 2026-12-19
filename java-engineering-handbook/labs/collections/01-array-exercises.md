# Lab 01: Array & ArrayList vs LinkedList Experiments

- **Objective:** Observe `ArrayList` 1.5x resizing, `Arrays.asList()` fixed-size constraints, and random-access vs sequential-insert trade-offs between `ArrayList` and `LinkedList`.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java ArrayLab.java` (single-file source launch).

```java
import java.util.*;

public class ArrayLab {
    public static void main(String[] args) {
        int n = 50_000;
        List<Integer> arrayList = new ArrayList<>(n); // pre-sized
        List<Integer> linkedList = new LinkedList<>();
        for (int i = 0; i < n; i++) {
            arrayList.add(i);
            linkedList.add(i);
        }

        // Compare random access at middle index
        long t1 = System.nanoTime();
        long sumA = 0;
        for (int i = 0; i < 1000; i++) sumA += arrayList.get(n / 2);
        long t2 = System.nanoTime();
        long sumL = 0;
        for (int i = 0; i < 1000; i++) sumL += linkedList.get(n / 2);
        long t3 = System.nanoTime();

        System.out.printf("ArrayList random get: %d us | LinkedList random get: %d us (sum=%d,%d)%n",
                (t2 - t1) / 1000, (t3 - t2) / 1000, sumA, sumL);

        // Experiment: fixed-size Arrays.asList trap
        List<String> fixed = Arrays.asList("A", "B");
        fixed.set(0, "Z"); // succeeds
        try { fixed.add("C"); } catch (UnsupportedOperationException e) {
            System.out.println("Caught expected UnsupportedOperationException on Arrays.asList().add()");
        }
    }
}
```

- **What to Observe:** `LinkedList.get(n/2)` is orders of magnitude slower due to $O(N)$ pointer traversal vs $O(1)$ array indexing.
- **Further Experiments:** Measure front insertion (`add(0, x)`) vs `ArrayDeque.addFirst(x)`.

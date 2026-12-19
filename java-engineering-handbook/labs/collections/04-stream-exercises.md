# Lab 04: Stream Pipelines, Lazy Evaluation, and Collectors

- **Objective:** Observe lazy vertical execution order, short-circuiting, `Collectors.toMap` duplicate-key merging, and `Collectors.teeing`.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java StreamLab.java`

```java
import java.util.*;
import java.util.stream.*;

public class StreamLab {
    record Tx(String user, long cents) {}

    public static void main(String[] args) {
        // 1. Lazy short-circuiting — notice only 1, 2, 3 are processed!
        Optional<Integer> firstEvenSquare = Stream.of(1, 2, 3, 4, 5)
                .peek(n -> System.out.println("filter saw: " + n))
                .filter(n -> n % 2 == 0)
                .map(n -> n * n)
                .findFirst();
        System.out.println("Result: " + firstEvenSquare.orElseThrow());

        // 2. Single-pass sum + count via Collectors.teeing
        List<Tx> txs = List.of(new Tx("A", 100), new Tx("B", 250), new Tx("A", 50));
        record Summary(long totalCents, long count) {}
        Summary s = txs.stream().collect(Collectors.teeing(
                Collectors.summingLong(Tx::cents),
                Collectors.counting(),
                Summary::new
        ));
        System.out.println(s);
    }
}
```

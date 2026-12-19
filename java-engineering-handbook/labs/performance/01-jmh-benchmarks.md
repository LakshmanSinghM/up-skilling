# Lab 01: JMH Microbenchmarking (String Concatenation vs StringBuilder)

- **Objective:** Set up a reproducible JMH benchmark verifying JIT warm-up and `Blackhole` dead-code elimination prevention.
- **Prerequisites:** JDK 17+, Maven 3.9+.

```xml
<!-- Add to pom.xml -->
<dependency>
    <groupId>org.openjdk.jmh</groupId>
    <artifactId>jmh-core</artifactId>
    <version>1.37</version>
</dependency>
<dependency>
    <groupId>org.openjdk.jmh</groupId>
    <artifactId>jmh-generator-annprocess</artifactId>
    <version>1.37</version>
    <scope>provided</scope>
</dependency>
```

```java
package com.example.labs;

import org.openjdk.jmh.annotations.*;
import org.openjdk.jmh.infra.Blackhole;
import java.util.concurrent.TimeUnit;

@BenchmarkMode(Mode.AverageTime)
@OutputTimeUnit(TimeUnit.NANOSECONDS)
@Warmup(iterations = 3, time = 1)
@Measurement(iterations = 5, time = 1)
@Fork(1)
@State(Scope.Thread)
public class LoopConcatBenchmark {
    @Param({"100"})
    public int n;

    @Benchmark
    public void plusInLoop(Blackhole bh) {
        String s = "";
        for (int i = 0; i < n; i++) s += i;
        bh.consume(s);
    }

    @Benchmark
    public void stringBuilder(Blackhole bh) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < n; i++) sb.append(i);
        bh.consume(sb.toString());
    }
}
```

- **What to Observe:** Run via `mvn clean package` and `java -jar target/benchmarks.jar` to observe warm-up vs steady-state C2 metrics without dead-code elimination.

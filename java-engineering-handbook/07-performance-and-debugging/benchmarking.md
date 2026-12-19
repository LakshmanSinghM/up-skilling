# JMH Benchmarking

## 1. Overview

**JMH (Java Microbenchmark Harness)**—maintained by OpenJDK authors—is the only reliable way to microbenchmark Java methods, handling JVM warm-up, fork isolation, dead-code elimination (`Blackhole`), and constant folding automatically.

---

## 2. Why It Matters

Naive `System.nanoTime()` loops inside `main()` measure cold Tier 0 interpreter noise, get warped by JIT dead-code elimination (where C2 deletes your entire computation because the result wasn't used!), or suffer from bimodal CPU profile pollution.

---

## 3. Internal Working

JMH runs benchmarks inside **separate forked JVM processes** (`@Fork`) through two phases:
1. **Warmup Iterations (`@Warmup`):** Lets HotSpot hit Tier 4 C2 JIT steady state before starting any timing clocks.
2. **Measurement Iterations (`@Measurement`):** Captures throughput (`ops/s`) or average latency (`ns/op`).
- **`Blackhole.consume(value)`:** Prevents C2 from realizing a computed return value is unused and deleting the loop.
- **`@State(Scope.Benchmark)`:** Supplies inputs via non-constant instance fields so C2 cannot **constant-fold** the result at JIT compile time!

---

## 4. Code Implementation

Maven dependency (`org.openjdk.jmh:jmh-core` + `jmh-generator-annprocess`):
```java
package com.example.benchmark;

import org.openjdk.jmh.annotations.*;
import org.openjdk.jmh.infra.Blackhole;
import java.util.concurrent.TimeUnit;

@BenchmarkMode(Mode.AverageTime)
@OutputTimeUnit(TimeUnit.NANOSECONDS)
@Warmup(iterations = 3, time = 1)
@Measurement(iterations = 5, time = 1)
@Fork(1)
@State(Scope.Thread)
public class StringBench {

    @Param({"10", "100"})
    private int count;

    @Benchmark
    public void concatWithBuilder(Blackhole bh) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < count; i++) {
            sb.append(i);
        }
        bh.consume(sb.toString()); // prevents dead-code elimination!
    }
}
```

---

## 5. Engineering Decisions

- **Use JMH** for comparing core algorithms, serialization overhead, regex vs string scan, or concurrent data structures (`AtomicLong` vs `LongAdder`).
- **Do NOT use JMH** for end-to-end REST/PostgreSQL benchmarks—network/DB I/O dominates; use k6, Gatling, or wrk2 against realistic staging containers instead.

---

## 6. Common Problems

- **Dead-code elimination:** Returning `void` without calling `Blackhole.consume()` lets C2 optimize the entire benchmark body to `0.3 ns` (empty loop)!
- **Constant folding:** Benchmarking `Math.sin(42.0)` with literal `42.0` instead of a `@State` field lets C2 precompute the result at compile time!
- **Forgetting `@Fork(1+)`:** Sharing one JVM across two benchmarks causes profile pollution (monomorphic -> megamorphic call sites).

---

## 7. Production Perspective

- Never trust unverified performance claims without reproducible JMH code run on consistent hardware with warm-up iterations and pinned CPU governors.

---

## 8. Related Topics

- [Module 05 — Bytecode and JIT](../05-jvm-internals/bytecode-and-jit.md)
- [cpu-profiling.md](cpu-profiling.md)

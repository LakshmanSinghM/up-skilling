# Bytecode and JIT Compilation

## 1. Overview

`javac` compiles `.java` into stack-based **bytecode** (`.class`). At runtime, HotSpot's **Tiered Compilation** starts in the fast **Interpreter**, collects profiling counters, and progressively compiles hot methods into native machine code via **C1** (client) and **C2** (server) JIT compilers.

---

## 2. Why It Matters

JIT optimizations (inlining, loop unrolling, dead-code elimination, scalar replacement via escape analysis) explain why JVM microbenchmarks fail without warm-up (need JMH!), why small focused methods run faster than giant monolithic methods, and why `CodeCache` exhaustion cripples throughput.

---

## 3. Internal Working

### Tiered Compilation Levels
- **Tier 0:** Interpreter (collects invocation & loop-backedge counters + branch/type profiles).
- **Tier 1–3:** **C1** (fast startup compilation with light profiling).
- **Tier 4:** **C2** (aggressive optimizing compiler on hot paths: method **inlining**, **monomorphic/bimorphic devirtualization**, **escape analysis** + scalar replacement, SIMD vectorization).

### Key C2 Optimizations
- **Method Inlining:** Replaces `call` overhead with the callee body directly (`-XX:MaxInlineSize=35` bytes cold, `-XX:FreqInlineSize=325` bytes hot!).
- **Escape Analysis & Scalar Replacement:** If an object created with `new` never escapes a method or thread, C2 eliminates the heap allocation completely and splits its fields into CPU registers / stack slots!
- **Deoptimization (Uncommon Trap):** If C2 optimistically assumed `Shape` always has runtime type `Circle` (monomorphic inlining), and suddenly `Rectangle` arrives, HotSpot safely **deoptimizes** back to Tier 0 interpreter and recompiles as polymorphic!

---

## 4. Code Implementation

Inspect bytecode with `javap -c -p MyClass.class`:
```java
package com.example.jvm;

public class BytecodeDemo {
    public static int add(int a, int b) {
        return a + b;
    }
    /*
     * javap -c output:
     *   0: iload_0     // push local var 0 (a) onto operand stack
     *   1: iload_1     // push local var 1 (b) onto operand stack
     *   2: iadd        // pop two ints, push sum
     *   3: ireturn     // return top of stack
     */
}
```

---

## 5. Engineering Decisions

- **Keep hot-path methods small (< 325 bytecode bytes):** Giant methods fail `-XX:FreqInlineSize` and miss C2 inlining + escape analysis!
- **Never benchmark Java without JMH:** Running `for (int i=0; i<1000; i++)` measures cold interpreter + C1 compilation noise, not steady-state C2 performance.

---

## 6. Common Problems

- **`CodeCache is full. Compiler has been disabled`:** Once Code Cache fills (`-XX:ReservedCodeCacheSize`, default 240 MB), new methods stay stuck in Tier 0 Interpreter forever—CPU jumps 5x–10x!
- **Megamorphic call sites (3+ concrete implementations at one interface call):** Defeat inline caching (`vtable` dispatch instead of direct inlined branch).

---

## 7. Production Perspective

- Observe JIT compilation in real time with `-XX:+PrintCompilation` (staging only) or JFR (`jdk.Compilation`, `jdk.CodeCacheFull`).
- Monitor Code Cache usage via Micrometer (`jvm.memory.used{id="CodeHeap 'non-nmethods'"}` etc.).

---

## 8. Related Topics

- [jvm-architecture.md](jvm-architecture.md)
- [Module 07 — JMH Benchmarking](../07-performance-and-debugging/benchmarking.md)

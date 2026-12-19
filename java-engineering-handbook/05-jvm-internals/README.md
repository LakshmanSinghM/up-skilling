# Module 05 — JVM Internals

HotSpot architecture, runtime memory areas, class loading phases, bytecode and JIT tiered compilation, Garbage Collectors (G1, ZGC, Shenandoah), object memory layout, safepoints, and production JVM flags.

---

## Contents

| File | Concept |
|------|---------|
| [jvm-architecture.md](jvm-architecture.md) | Runtime data areas (Heap, Metaspace, Stack, PC, Code Cache), execution engine |
| [class-loading.md](class-loading.md) | Loading/Linking/Initialization, parent delegation, ClassLoader leaks |
| [bytecode-and-jit.md](bytecode-and-jit.md) | `javap` bytecode, Interpreter vs C1/C2 JIT, inlining, escape analysis, deopt |
| [garbage-collection.md](garbage-collection.md) | GC roots, tri-color marking, Parallel vs G1 vs ZGC vs Shenandoah |
| [memory-layout.md](memory-layout.md) | Object headers (Mark + Klass), Compressed Oops (`-Xmx < 32GB`), field alignment |
| [safepoints-and-pauses.md](safepoints-and-pauses.md) | Stop-the-world safepoints, Time-To-Safepoint (TTSP), counted loop traps |
| [jvm-flags-and-tuning.md](jvm-flags-and-tuning.md) | Container-aware heap sizing, `-Xlog:gc*`, OOM crash flags, NMT |

---

## Prerequisites

- [Module 01 — Memory and References](../01-core-java/memory-and-references.md)

## What Comes Next

- [Module 06 — Java Versions](../06-java-versions/README.md)
- [Module 07 — Performance and Debugging](../07-performance-and-debugging/README.md)

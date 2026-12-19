# Module 07 — Performance and Debugging

Practical JVM diagnostics: `jcmd`, `jstack`, `jmap`, `jstat`, Java Flight Recorder (JFR), `async-profiler` flame graphs, heap dump analysis, GC tuning, and JMH benchmarking.

---

## Contents

| File | Concept |
|------|---------|
| [profiling-tools.md](profiling-tools.md) | `jcmd`, JFR, JDK Mission Control (JMC), `async-profiler`, VisualVM |
| [gc-tuning.md](gc-tuning.md) | Reading `-Xlog:gc*`, allocation rates, G1 vs ZGC tuning decisions |
| [memory-leak-detection.md](memory-leak-detection.md) | Heap dumps (`hprof`), Shallow vs Retained size, Dominator Tree, common leak patterns |
| [cpu-profiling.md](cpu-profiling.md) | Sampling vs instrumentation, safepoint bias, flame graphs, lock contention profiling |
| [jvm-flags-reference.md](jvm-flags-reference.md) | Diagnostic, logging, GC, memory, and crash-dump flags reference |
| [benchmarking.md](benchmarking.md) | JMH setup, dead-code elimination, constant folding, JIT warm-up |
| [debugging-production.md](debugging-production.md) | Incident triage workflow: CPU 100%, thread deadlocks, OOM, latency spikes |

---

## Prerequisites

- [Module 05 — JVM Internals](../05-jvm-internals/README.md)

## What Comes Next

- [Module 08 — Production Java](../08-production-java/README.md)

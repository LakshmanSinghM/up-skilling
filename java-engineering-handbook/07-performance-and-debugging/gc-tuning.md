# GC Tuning

## 1. Overview

Effective GC tuning focuses on **lowering object allocation rate** first, sizing heap cleanly (`-Xms`, `-Xmx`), selecting the right collector (**G1** vs **Generational ZGC**), and validating changes against unified GC logs (`-Xlog:gc*`)—never guessing flags blindly.

---

## 2. Why It Matters

High allocation churn (e.g., MBs/sec of short-lived JSON buffers or boxed collections) forces frequent Young GCs and premature promotion into Old Gen, causing multi-hundred-millisecond Mixed/Full GCs.

---

## 3. Internal Working

Key metrics to extract from GC logs (`GCEasy` or manual inspection):
1. **Allocation Rate (MB/s):** How fast Eden fills up (`Eden Before -> After` divided by time between Young GCs).
2. **Promotion Rate (MB/s):** How much memory survives Young GC and moves into Old Gen (`Tenuring`). High promotion means either short-lived objects outlive Young Gen (Young Gen too small!) or a memory leak.
3. **Throughput %:** `% time spent in application` vs `% time in STW GC` (healthy OLTP target: **> 98–99%**, latency target: p99 pause < SLA).
4. **Pause Cause:** `G1 Evacuation Pause (young)`, `G1 Humongous Allocation`, `To-space exhausted` (bad—heap too full!).

---

## 4. Code Implementation

```bash
# Step 1: Collect unified GC logs (Java 11–25)
java -XX:+UseG1GC -Xms4g -Xmx4g \
  -Xlog:gc*,gc+age=trace,safepoint:file=/var/log/gc.log:time,uptime:filecount=5,filesize=20m \
  -jar app.jar

# Step 2: Watch live GC stats in CLI (1000ms interval)
jstat -gcutil <pid> 1000
```

---

## 5. Engineering Decisions

- **Symptom: Frequent Young GCs (> 1/sec) with low survival** -> Increase heap size (G1 dynamically enlarges Young Gen) or profile allocations (`async-profiler -e alloc`) to eliminate unnecessary object churn.
- **Symptom: `To-space exhausted` / G1 Full GC** -> Heap is too small or `-XX:InitiatingHeapOccupancyPercent` (default 45%) starts concurrent Old marking too late -> increase `-Xmx` or lower `IHOP` (`-XX:InitiatingHeapOccupancyPercent=35`).
- **Symptom: `Humongous Allocation` pauses** -> Increase `-XX:G1HeapRegionSize` (e.g., `16m` or `32m`) or fix code allocating > 1 MB contiguous arrays.
- **Symptom: G1 pauses still violate < 10 ms p99 SLA** -> Switch to **Generational ZGC** (`-XX:+UseZGC -XX:+ZGenerational` on Java 21, `-XX:+UseZGC` on 23+).

---

## 6. Common Problems

- **Setting `-Xmn` (fixed Young Gen size) with G1 GC:** Disables G1's adaptive pause-time goal (`MaxGCPauseMillis`)! Never hardcode `-Xmn` or `-XX:NewRatio` with G1.
- **Tuning GC flags to mask a real memory leak:** Only delays the inevitable `OutOfMemoryError`.

---

## 7. Production Perspective

- In Micrometer/Prometheus, alert when `jvm_gc_pause_seconds_max` spikes or `rate(jvm_gc_pause_seconds_sum[5m]) > 0.05` (> 5% CPU time lost to GC).

---

## 8. Related Topics

- [Module 05 — Garbage Collection](../05-jvm-internals/garbage-collection.md)
- [memory-leak-detection.md](memory-leak-detection.md)

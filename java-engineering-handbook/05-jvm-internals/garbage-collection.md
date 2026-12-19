# Garbage Collection Internals

## 1. Overview

HotSpot garbage collectors trace live object graphs starting from **GC Roots** (active thread stack locals, `static` fields, JNI handles, active `Thread`s) and reclaim unreachable memory automatically. Modern Java offers **Parallel GC**, **G1 GC** (default since Java 9), **ZGC** (sub-millisecond pauses, Generational ZGC default in Java 23+), and **Shenandoah**.

---

## 2. Why It Matters

Picking the wrong GC—or misconfiguring heap bounds—causes multi-second Stop-The-World (STW) pauses that trigger Kubernetes liveness probe restarts, Kafka consumer group rebalances, and p99 API latency spikes.

---

## 3. Internal Working

### Generational Hypothesis
Most objects die young (HTTP request DTOs, iterators, `StringBuilder`s). Separating **Young Generation** (Eden + Survivor S0/S1) from **Old Generation** lets collectors sweep 95%+ of garbage quickly via copying collectors without scanning long-lived caches.

### Collector Internals Compared
- **G1 GC (Default Java 9+):** Splits heap into ~2,048 equal regions (1–32 MB each). Uses **SATB (Snapshot-At-The-Beginning)** concurrent marking and **Remembered Sets (RSet)** + **Card Tables** (updated by post-write barriers) so Young collections don't scan the whole Old gen. Evacuates regions with the *most garbage first* ("Garbage-First") to meet `-XX:MaxGCPauseMillis=200`. Objects > 50% of a region go to **Humongous regions** (contiguous Old regions).
- **ZGC (Production Java 15+, Generational ZGC in 21/23+):** Uses **colored pointers** and **load barriers** to mark and *relocate/compact* objects **concurrently** while application threads run—keeping STW pauses strictly **< 1 ms** (typically ~0.05 ms) regardless of heap size (4 GB to 16 TB!).
- **Shenandoah (Production Java 15+):** Uses **Brooks/load-reference barriers** to evacuate concurrently with sub-10ms pauses.

---

## 4. Code Implementation

Enable detailed unified GC logging (Java 9–25) to observe Young vs Mixed vs Full GCs:
```bash
# Lightweight production GC logging with automatic rotation
java -XX:+UseG1GC -Xms2g -Xmx2g \
  -Xlog:gc*:file=logs/gc.log:time,uptime,level,tags:filecount=5,filesize=20m \
  -jar app.jar

# Low-latency ZGC (Java 21: add -XX:+ZGenerational; Java 23+: generational is default)
java -XX:+UseZGC -XX:+ZGenerational -Xms4g -Xmx4g -jar app.jar
```

---

## 5. Engineering Decisions

| Workload | Recommended GC | Target Pause | Trade-off |
|----------|---------------|--------------|-----------|
| **General Spring Boot APIs / Microservices** | **G1 GC** (Default) | 10–200 ms | Best balance of throughput, RAM footprint, and pause latency |
| **Ultra-low-latency APIs (p99 < 10ms) / Large Heaps (> 16 GB)** | **Generational ZGC** | **< 1 ms** | ~5–15% higher CPU/memory overhead for load barriers |
| **Batch / Offline ETL (max throughput, pauses irrelevant)** | **Parallel GC** | 100 ms–2 s | Highest raw throughput, lowest barrier overhead |
| **Tiny CLI / Memory-starved single-core container** | **Serial GC** | 10–100 ms | Minimal JVM memory footprint |

---

## 6. Common Problems

- **Humongous Allocation Storms in G1:** Allocating giant byte arrays (> half of a G1 region size, e.g., > 1–2 MB JSON blobs) forces immediate Old-gen Humongous allocations, triggering premature Full GCs! Fix: stream payloads or bump `-XX:G1HeapRegionSize=16m`.
- **Promotion Failure / To-Space Exhausted:** Heap is too full for G1 to copy survivors -> falls back to an expensive STW Full GC.

---

## 7. Production Perspective

- Never invoke `System.gc()` in application code (and pass `-XX:+DisableExplicitGC` in production, or `-XX:+ExplicitGCInvokesConcurrent` if libraries like DirectByteBuffer cleaners call it).
- Set `-Xms` == `-Xmx` on dedicated backend services to avoid heap resize churn under traffic spikes.

---

## 8. Related Topics

- [safepoints-and-pauses.md](safepoints-and-pauses.md)
- [Module 07 — GC Tuning](../07-performance-and-debugging/gc-tuning.md)

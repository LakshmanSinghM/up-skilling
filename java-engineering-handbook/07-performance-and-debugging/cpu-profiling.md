# CPU Profiling and Flame Graphs

## 1. Overview

CPU profiling identifies which call stacks consume the most CPU cycles (`cpu` mode) or wall-clock wait time (`wall` mode, including I/O & locks). **Flame graphs** visualize aggregated stack samples where width represents % of total time—making hotspots instantly obvious.

---

## 2. Why It Matters

Legacy profilers suffered from **safepoint bias**—only sampling threads at JVM safepoints, misreporting hot tight loops or native methods. `async-profiler` eliminates safepoint bias and captures both Java and native frames cleanly.

---

## 3. Internal Working

### How to Read a Flame Graph
- **Y-axis:** Call stack depth (bottom = thread entry `main`/`Tomcat worker`, top = leaf method actually running on CPU).
- **X-axis:** Alphabetical or trace order—**width** of a plateau (not height!) is what matters! Wide flat plateaus at the top represent methods burning CPU themselves (self time).
- **CPU vs Wall-Clock:**
  - `cpu` samples only `RUNNABLE` threads actively executing instructions (finds regex backtracking, JSON serialization, hashing, GC threads).
  - `wall` samples *all* threads including `WAITING`/`BLOCKED` (finds slow JDBC queries, HTTP timeouts, lock contention).

---

## 4. Code Implementation

```bash
# 1. CPU Flame Graph (finds CPU burn)
./asprof -d 30 -e cpu -f cpu-flame.html <pid>

# 2. Wall-Clock Flame Graph (finds why an endpoint is slow even at low CPU!)
./asprof -d 30 -e wall -t -f wall-flame.html <pid>

# 3. Allocation Flame Graph (finds which code allocates MBs/sec driving GC!)
./asprof -d 30 -e alloc -f alloc-flame.html <pid>

# 4. Lock Contention Flame Graph
./asprof -d 30 -e lock -f lock-flame.html <pid>
```

---

## 5. Engineering Decisions

- **Always start with `wall` + `cpu` together** when debugging high latency: if CPU is 15% yet p99 latency is 2 seconds, `cpu` won't show the slow HTTP/DB call—`wall` (`-t` per thread) will!
- **Run `alloc` profiling** whenever Young GC frequency is high, even if total CPU looks normal.

---

## 6. Common Problems

- **Compiling `Pattern.compile(regex)` inside a hot request loop:** Shows up immediately in CPU flame graphs under `java.util.regex.Pattern.compile`. Always hoist `Pattern` to `private static final`.
- **Creating `ObjectMapper` per request:** Shows up as wide reflection/introspection plateaus in both `cpu` and `alloc` flame graphs. Reuse one Spring-managed singleton `ObjectMapper`.

---

## 7. Production Perspective

- Continuous profiling (Pyroscope / Datadog Continuous Profiler / Grafana Phlare using `async-profiler` or JFR) lets teams compare yesterday's flame graph against today's after a slow deployment without reproducing locally.

---

## 8. Related Topics

- [profiling-tools.md](profiling-tools.md)
- [debugging-production.md](debugging-production.md)

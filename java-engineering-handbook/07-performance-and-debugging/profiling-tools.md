# Profiling Tools (`jcmd`, JFR, `async-profiler`)

## 1. Overview

Modern JVM profiling relies on low-overhead (< 1–2% CPU) production-safe tools: **`jcmd`** (the Swiss-army CLI replacing `jstack`/`jmap`/`jstat`), **Java Flight Recorder (JFR)** + **JDK Mission Control (JMC)**, and **`async-profiler`** (CPU/allocation/wall-clock flame graphs without safepoint bias).

---

## 2. Why It Matters

Attaching a heavy instrumenting profiler (old JProfiler/YourKit modes) or taking blocking live heap dumps (`jmap -histo:live`) in production stalls live traffic. Low-overhead JFR and sampling profilers diagnose issues safely under real load.

---

## 3. Internal Working

- **JFR (Java Flight Recorder):** Built directly into HotSpot (open-sourced in Java 11). Writes binary events (`jdk.ExecutionSample`, `jdk.ObjectAllocationInNewTLAB`, `jdk.JavaMonitorEnter`, `jdk.GCPhasePause`) into ring buffers with < 1% overhead.
- **`async-profiler`:** Uses Linux `perf_events` + `AsyncGetCallTrace` (or JEP 435-era signals) to sample both **Java frames AND native C++/kernel frames** without waiting for JVM safepoints!

---

## 4. Code Implementation

Essential CLI commands for live JVM inspection:
```bash
# 1. Find JVM PID
jcmd -l

# 2. Thread dump (non-invasive alternative to jstack)
jcmd <pid> Thread.print > threads.txt

# 3. Class histogram WITHOUT triggering a Full GC (omit :live in production!)
jcmd <pid> GC.class_histogram > histo.txt

# 4. Record 60s JFR profile safely in production
jcmd <pid> JFR.start name=prod-check settings=profile duration=60s filename=/tmp/recording.jfr

# 5. Native Memory Tracking (requires -XX:NativeMemoryTracking=summary at startup)
jcmd <pid> VM.native_memory summary

# 6. async-profiler CPU flame graph (60s)
./asprof -d 60 -e cpu -f /tmp/cpu-flame.html <pid>
```

---

## 5. Engineering Decisions

- **Use `jcmd`** as your unified CLI tool—prefer `jcmd <pid> GC.heap_dump` over legacy `jmap`.
- **Use `async-profiler`** when chasing CPU hotspots, wall-clock I/O blocking, or high allocation rates via visual SVG/HTML flame graphs.
- **Use JFR (`settings=profile`) + JMC** for holistic correlation across GC pauses, lock contention, thread states, and virtual-thread pinning (`jdk.VirtualThreadPinned`).

---

## 6. Common Problems

- **Running `jmap -histo:live` or `jmap -dump:live` in production:** The `:live` flag forces an immediate **Stop-The-World Full GC** before collecting, freezing a 16 GB service for seconds! Omit `:live` unless absolutely required.
- **Profiling inside Docker without `CAP_SYS_PERFMON` / `perf_event_paranoid`:** `async-profiler` CPU mode falls back to `itimer` or `ctimer` (`-e itimer` / `-e wall`) when `perf_events` is blocked in restricted containers.

---

## 7. Production Perspective

- Enable JFR continuous flight recording (`-XX:StartFlightRecording=disk=true,maxsize=500m,maxage=1h,dumponexit=true`) in critical services so you can dump the last 60 minutes of telemetry immediately after an incident.

---

## 8. Related Topics

- [cpu-profiling.md](cpu-profiling.md)
- [memory-leak-detection.md](memory-leak-detection.md)
- [debugging-production.md](debugging-production.md)

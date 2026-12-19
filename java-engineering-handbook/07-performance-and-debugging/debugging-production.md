# Production Debugging Playbook

## 1. Overview

Systematic incident triage workflow for diagnosing live Java production failures—100% CPU spikes, frozen/deadlocked threads, sudden p99 latency jumps, and `OutOfMemoryError` crashes—without blindly restarting pods before capturing evidence.

---

## 2. Why It Matters

Restarting a failing pod wipes out the thread state, heap, and JFR buffer needed to find the root cause—guaranteeing the outage repeats an hour later. Capture diagnostics in 30 seconds first, *then* bounce the instance.

---

## 3. Incident Triage Matrix

### Scenario A: CPU Spikes to 100%
1. Find busy OS threads inside the JVM process (`top -H -p <pid>` on Linux).
2. Convert the top CPU thread ID (`TID`) to hex (`printf "%x\n" <tid>` -> e.g. `0x4a2f`).
3. Take a thread dump (`jcmd <pid> Thread.print`) and search for `nid=0x4a2f`—if it's a `GC Thread#` or `G1 Conc#`, you have **GC thrashing** (heap full!); if it's an HTTP worker, inspect the stack trace (infinite loop, regex backtracking) or run `async-profiler -e cpu` for 15s.

### Scenario B: Requests Hanging / Thread Pool Exhausted (Low CPU!)
1. Take **3 thread dumps 5–10 seconds apart** (`jcmd <pid> Thread.print > td1.txt`, repeat).
2. Look for:
   - `"Found one Java-level deadlock"` at the bottom of `jstack`/`Thread.print`.
   - Hundreds of `http-nio-8080-exec-*` threads stuck in `WAITING` on `HikariPool.getConnection` (DB pool leak/starvation) or `RUNNABLE` inside `SocketInputStream.read` (missing HTTP client timeout!).
   - Threads stuck across all 3 dumps on the exact same line.

### Scenario C: Sudden Latency Spikes (Sawtooth / Stalls)
1. Check `gc.log` (`jstat -gcutil <pid> 1000`) for Full GCs or long Mixed GCs.
2. Check safepoint log (`-Xlog:safepoint`) for high TTSP wait times.
3. On Java 21 virtual threads, check JFR for `jdk.VirtualThreadPinned`.

### Scenario D: Container Killed (`Exit Code 137` / OOM)
1. Check `dmesg` / K8s events (`OOMKilled`) vs `hs_err_pid*.log` vs `.hprof` heap dump.
2. If Heap (`-Xmx`) wasn't full, inspect `jcmd <pid> VM.native_memory summary` for Metaspace, Thread Stacks, or Direct ByteBuffer growth.

---

## 4. Quick-Capture Triage Script (Linux Container)

```bash
PID=$(jcmd | awk '!/JCmd/ {print $1; exit}')
mkdir -p /tmp/diag
jcmd "$PID" Thread.print > /tmp/diag/threads_1.txt
sleep 5
jcmd "$PID" Thread.print > /tmp/diag/threads_2.txt
jcmd "$PID" GC.class_histogram > /tmp/diag/histo.txt
jcmd "$PID" VM.native_memory summary > /tmp/diag/nmt.txt
jcmd "$PID" JFR.dump name=1 filename=/tmp/diag/recent.jfr 2>/dev/null || true
```

---

## 5. Engineering Decisions

- **Always capture 2–3 snapshots** rather than 1 thread dump: a single snapshot shows a moment in time; comparing two snapshots 5 seconds apart proves which threads are genuinely stuck vs merely caught mid-request.

---

## 6. Common Problems

- **Missing `-XX:+HeapDumpOnOutOfMemoryError` or `-XX:NativeMemoryTracking=summary`:** Discovering you lack crash flags *during* an incident. Bake them into your standard base Docker entrypoint image once!

---

## 7. Production Perspective

- Pair diagnostic snapshots with Spring Boot Actuator `/actuator/metrics` and distributed traces (`traceId` in MDC logs) so you can link a single slow HTTP request directly to the slow thread dump stack or SQL query.

---

## 8. Related Topics

- [profiling-tools.md](profiling-tools.md)
- [memory-leak-detection.md](memory-leak-detection.md)
- [Module 08 — Metrics and Tracing](../08-production-java/metrics-and-tracing.md)

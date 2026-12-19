# Safepoints and Pauses

## 1. Overview

A **Safepoint** is a point during execution where a thread's state (registers, stack pointers, object references) is completely known and consistent so the JVM can safely pause it for Stop-The-World (STW) operations like GC root scanning, thread dumps (`jstack`), or JIT deoptimization.

---

## 2. Why It Matters

Your GC log might say GC itself only took `5 ms`, yet the application stalled for `2,000 ms`! That hidden `1,995 ms` is often **Time-To-Safepoint (TTSP)**—all threads waiting on *one* rogue thread running a counted loop or slow disk swap before pausing.

---

## 3. Internal Working

- **Cooperative Safepoint Polling:** JIT-compiled code inserts cheap safepoint poll instructions (reading a protected page) at method exits and **uncounted** loop back-edges.
- **Counted Loop Trap:** For performance, JIT C2 omits safepoint polls inside tight `for (int i = 0; i < n; i++)` loops (if `i` is `int`)! If `n = 2_000_000_000`, all other threads stall for seconds waiting for that single loop to finish (fixed/improved via Loop Strip Mining in Java 10+).
- **Thread-Local Handshakes (Java 10+):** Lets the JVM pause **one thread individually** (e.g., for `jstack` or lock revocation) without triggering a global Stop-The-World safepoint across all threads.

---

## 4. Code Implementation

Enable safepoint logging to separate TTSP wait time from actual VM operation time:
```bash
# Java 11+ unified logging for safepoints
java -Xlog:safepoint=info:file=safepoint.log:time,uptime -jar app.jar
```
Sample log fields to inspect:
- `Reaching safepoint`: **TTSP** (how long waiting for slow threads to hit a poll).
- `At safepoint`: actual STW operation duration (GC pause, thread dump, etc.).

---

## 5. Engineering Decisions

- Use `long` loop counters (`for (long i = 0; ...)` instead of `int`) for multi-million-iteration CPU loops if safepoint TTSP spikes occur on older JDKs, or rely on Java 11+ Loop Strip Mining (`-XX:+UseCountedLoopSafepoints`).
- Avoid triggering frequent `jstack`, heap histograms (`jmap -histo:live`), or JMX full-thread-dump polling every second in production—they trigger safepoints/handshakes.

---

## 6. Common Problems

- **Memory-mapped I/O (`MappedByteBuffer`) page faults during safepoints:** A thread blocked on a major OS disk page fault inside memory-mapped I/O cannot reach its next safepoint poll until disk I/O completes, freezing every other thread in the JVM!
- **Swapping JVM memory to disk:** Linux swapping during a GC pause inflates a 20 ms STW pause into a 30-second outage. Always disable OS swap (`vm.swappiness=0`) on JVM hosts!

---

## 7. Production Perspective

- In low-latency trading or real-time APIs, monitor both **GC pause time** AND **Safepoint TTSP** via `-Xlog:safepoint` or JFR `jdk.SafepointBegin`/`jdk.SafepointWaitBlocked`.

---

## 8. Related Topics

- [garbage-collection.md](garbage-collection.md)
- [Module 07 — GC Tuning](../07-performance-and-debugging/gc-tuning.md)

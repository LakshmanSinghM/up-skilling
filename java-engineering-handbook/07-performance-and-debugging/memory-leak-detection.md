# Memory Leak Detection

## 1. Overview

In Java, a memory leak occurs when objects are no longer needed by the application logic, yet remain reachable from a **GC Root** via forgotten references—gradually filling Old Gen until `OutOfMemoryError: Java heap space` or `GC overhead limit exceeded`.

---

## 2. Why It Matters

Restarting pods every 6 hours hides leaks temporarily until traffic doubles and pods crash under peak load. Capturing and reading a `.hprof` heap dump with **Eclipse MAT** or **IntelliJ Profiler** pinpoints the exact leaking collection in minutes.

---

## 3. Internal Working

### Shallow Size vs Retained Size
- **Shallow Size:** Memory consumed by the object itself (header + fields). An `ArrayList` object has a tiny ~24-byte shallow size.
- **Retained Size:** Total memory that would be freed if this object were garbage-collected (includes all objects reachable *only* through it). In a leak, **Dominator Tree** sorted by *Retained Heap* immediately highlights the root container holding gigabytes!

### Classic Java Leak Patterns
1. **Unbounded static/singleton `Map` or `List` caches** without eviction (use Caffeine with `maximumSize` / `expireAfterWrite`).
2. **`ThreadLocal` values never removed** in Tomcat/executor worker pools.
3. **Listener/Observer registrations** on singleton event buses where short-lived listeners never unsubscribe.
4. **Unclosed `InputStream` / JDBC `Connection` / `Stream<Path>`** leaking native descriptors and buffers.
5. **Non-static inner classes / capturing lambdas** holding implicit `this` reference to giant enclosing objects.

---

## 4. Code Implementation

```java
package com.example.debugging;

import java.util.*;

public class MemoryLeakPatterns {
    // BAD: Unbounded in-memory cache — leaks until OOM!
    private static final Map<String, byte[]> BROKEN_CACHE = new HashMap<>();

    // GOOD: Bounded LRU cache (or Caffeine in production)
    private static final Map<String, byte[]> BOUNDED_CACHE = Collections.synchronizedMap(
        new LinkedHashMap<>(16, 0.75f, true) {
            @Override
            protected boolean removeEldestEntry(Map.Entry<String, byte[]> eldest) {
                return size() > 1000;
            }
        }
    );

    public static void main(String[] args) {
        BOUNDED_CACHE.put("key-1", new byte[1024]);
        System.out.println("Bounded cache size: " + BOUNDED_CACHE.size());
    }
}
```

Capture heap dump safely on demand or on OOM:
```bash
# On OOM automatically:
-XX:+HeapDumpOnOutOfMemoryError -XX:HeapDumpPath=/dumps/oom.hprof

# Live dump without forcing Full GC (pass -all or omit :live):
jcmd <pid> GC.heap_dump /tmp/snapshot.hprof
```

---

## 5. Engineering Decisions

- **Compare two heap dumps (`snapshot1.hprof` vs `snapshot2.hprof`)** taken 30 minutes apart if a single dump looks ambiguous—check which classes show monotonic growth in instance count and retained bytes.

---

## 6. Common Problems

- **Confusing high heap usage with a leak:** If Old Gen drops back down after Mixed GC (sawtooth pattern returning to a flat baseline), you do *not* have a leak—only high allocation or too-small heap. A true leak shows a rising post-GC baseline trend!
- **Ignoring off-heap leaks:** If OS RSS grows while Heap stays flat in `jstat`, check Native Memory Tracking (`VM.native_memory`) for DirectByteBuffers, JNI native libs, or Metaspace!

---

## 7. Production Perspective

- Automate dumping `.hprof` to persistent volume or S3 on crash; never open a 16 GB `.hprof` on a 8 GB laptop—use headless Eclipse MAT (`ParseHeapDump.sh`) or sample allocations via JFR (`jdk.OldObjectSample`) which tracks leaking object paths in < 1% overhead without full heap dumps!

---

## 8. Related Topics

- [profiling-tools.md](profiling-tools.md)
- [Module 01 — Memory and References](../01-core-java/memory-and-references.md)

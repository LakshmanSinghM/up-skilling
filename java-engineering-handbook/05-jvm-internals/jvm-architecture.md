# JVM Architecture & Runtime Memory Areas

## 1. Overview

The HotSpot JVM executes `.class` bytecode using an **Execution Engine** (Interpreter + JIT Compilers + GC) backed by distinct **Runtime Data Areas**—some shared across all threads (Heap, Metaspace, Code Cache), others private per thread (JVM Stack, PC Register, Native Stack).

---

## 2. Why It Matters

When a Java container gets OOM-killed by Kubernetes (`Exit Code 137`) even though `-Xmx` wasn't reached, the culprit is almost always **non-heap native memory**: Metaspace, Code Cache, Direct `ByteBuffer`s, or Thread Stacks (`threads × -Xss`).

---

## 3. Internal Working

```text
+-------------------------------------------------------------------------+
|                        JVM SHARED MEMORY AREAS                          |
|  [ Heap (-Xms / -Xmx) ]   [ Metaspace (-XX:MaxMetaspaceSize) ]         |
|  [ Code Cache (JIT)   ]   [ Direct Memory (-XX:MaxDirectMemorySize) ]   |
+-------------------------------------------------------------------------+
|                      PER-THREAD MEMORY AREAS                            |
|  Thread 1: [ JVM Stack (-Xss) ] [ PC Register ] [ Native Method Stack ] |
|  Thread 2: [ JVM Stack (-Xss) ] [ PC Register ] [ Native Method Stack ] |
+-------------------------------------------------------------------------+
```

| Area | Scope | Stores | Error on Exhaustion |
|------|-------|--------|---------------------|
| **Heap** | Shared | Object instances, arrays, String Pool | `OutOfMemoryError: Java heap space` / `GC overhead limit` |
| **Metaspace** | Shared (Native) | Class metadata, method descriptors, static metadata | `OutOfMemoryError: Metaspace` |
| **Code Cache** | Shared (Native) | JIT-compiled native machine code | JIT disables compilation (massive slowdown!) |
| **Direct Memory** | Shared (Native) | Off-heap `ByteBuffer.allocateDirect()` (Netty/Kafka) | `OutOfMemoryError: Direct buffer memory` |
| **JVM Stack** | Per-thread | Stack frames (local vars, operand stack, return addr) | `StackOverflowError` |

---

## 4. Code Implementation

```java
package com.example.jvm;

import java.lang.management.*;

public class RuntimeMemoryInspect {
    public static void main(String[] args) {
        MemoryMXBean mem = ManagementFactory.getMemoryMXBean();
        System.out.println("Heap usage:     " + mem.getHeapMemoryUsage());
        System.out.println("Non-Heap usage: " + mem.getNonHeapMemoryUsage());

        for (MemoryPoolMXBean pool : ManagementFactory.getMemoryPoolMXBeans()) {
            System.out.printf("Pool %-28s type=%-9s used=%d MB%n",
                pool.getName(), pool.getType(), pool.getUsage().getUsed() / (1024 * 1024));
        }
    }
}
```

---

## 5. Engineering Decisions

- Always budget container RAM (`limits.memory`) = `Heap (-Xmx)` + `Metaspace` + `Thread Stacks` + `Direct Memory` + `Code Cache` + ~15% OS/JVM overhead.
- Never set `-Xmx` equal to 100% of container memory—leave 25–30% headroom for native/non-heap regions!

---

## 6. Common Problems

- **Unbounded Metaspace:** By default `-XX:MaxMetaspaceSize` is unlimited; dynamic proxy/class generation leaks can consume all host RAM until the Linux OOM killer kills the pod.
- **Unbounded Direct Memory:** Netty/Lettuce/Kafka clients allocate off-heap buffers; always cap `-XX:MaxDirectMemorySize` in memory-constrained containers.

---

## 7. Production Perspective

- Enable **Native Memory Tracking** (`-XX:NativeMemoryTracking=summary`) in staging and inspect with `jcmd <pid> VM.native_memory summary` whenever RSS exceeds `-Xmx`.

---

## 8. Related Topics

- [class-loading.md](class-loading.md)
- [jvm-flags-and-tuning.md](jvm-flags-and-tuning.md)
- [Module 08 — Configuration Management](../08-production-java/configuration-management.md)

# Memory and References

## 1. Overview

The JVM manages two primary memory regions: the **stack** (per-thread, method frames) and the **heap** (shared, all objects). Java's reference types come in four strengths — strong, soft, weak, and phantom — each controlling how the GC treats the referenced object. Understanding object reachability is the foundation of memory leak analysis.

---

## 2. Why It Matters

Memory leaks in Java are almost always caused by unintended strong references keeping objects alive longer than expected. Understanding reference types and GC reachability is prerequisite for diagnosing leaks in production, analyzing heap dumps, and using caches correctly.

---

## 3. Internal Working

### Stack

One stack per thread. Contains:
- **Stack frames** — created on method entry, discarded on method return.
- Each frame holds: local variables, method parameters, the operand stack (working space for bytecode operations), and a reference to the runtime constant pool.

Stack memory is automatically reclaimed when a frame is popped (method returns). No GC involvement.

Default stack size: JVM-dependent (typically 256KB–1MB). Set with `-Xss`.

**StackOverflowError**: caused by excessively deep recursion filling the stack. Not a heap issue.

### Heap

Shared across all threads. All `new` allocations go here (with escape analysis optimization: the JIT can allocate on the stack if the object does not escape the method, but this is not guaranteed).

Heap structure (HotSpot G1 GC, Java 9+):
```
Heap
├── Young Generation (newly allocated objects)
│   ├── Eden Space (most new objects start here)
│   └── Survivor Spaces S0, S1 (surviving objects before tenuring)
└── Old Generation (long-lived, tenured objects)
```

Minor GC: collects young generation (fast, frequent).
Major/Full GC: collects old generation (slower, less frequent, stop-the-world).

### Reference Strength

The GC uses reachability to decide which objects to collect. The strength of a reference controls the GC's behavior:

| Reference Type | GC Behavior | Java Class | Typical Use |
|---------------|-------------|-----------|------------|
| **Strong** | Never collected if reachable | Normal field or variable | Everything by default |
| **Soft** | Collected only when JVM needs memory | `SoftReference<T>` | Memory-sensitive caches |
| **Weak** | Collected at next GC if no strong reference | `WeakReference<T>` | `WeakHashMap`, canonicalizing maps |
| **Phantom** | Enqueued after finalization; memory not yet freed | `PhantomReference<T>` | Pre-mortem cleanup |

### Object Reachability

An object is **strongly reachable** if there is a chain of strong references from any GC root to it.

GC roots are:
- Local variables in active stack frames.
- Static fields of loaded classes.
- JNI references.
- Thread objects themselves.

An object with no path from any GC root is eligible for collection.

---

## 4. Code Implementation

### Stack vs Heap Allocation

```java
package com.example.memory;

public class StackHeapDemo {

    public static void main(String[] args) {
        processOrder(42);
    }

    static void processOrder(int orderId) {
        // orderId → int primitive → stored in this stack frame
        // result  → reference variable → stored in this stack frame
        //           but it points to a String object on the HEAP

        int discount = 10;         // stack
        String status = "ACTIVE";  // "status" reference is on stack, String object on heap
        Order order = fetchOrder(orderId);  // "order" reference on stack, Order on heap

        // When processOrder() returns:
        // - discount, status, order variables are discarded (stack frame popped)
        // - If no other references to the Order object exist, it becomes GC-eligible
    }

    static Order fetchOrder(int id) {
        return new Order(id);  // allocated on heap
    }

    record Order(int id) {}
}
```

### Weak References and WeakHashMap

```java
package com.example.memory;

import java.lang.ref.WeakReference;
import java.util.WeakHashMap;

public class WeakReferenceDemo {

    public static void main(String[] args) throws InterruptedException {

        // WeakReference: GC can collect the referent when no strong reference exists
        Object obj = new Object();
        WeakReference<Object> weak = new WeakReference<>(obj);

        System.out.println(weak.get());  // not null — obj is still strongly referenced

        obj = null;  // remove strong reference
        System.gc(); // hint to GC (not guaranteed to run)
        Thread.sleep(100);
        System.out.println(weak.get());  // likely null — GC may have collected it

        // WeakHashMap: keys are held by weak references
        // When a key has no strong reference elsewhere, the entry is removed
        WeakHashMap<String, String> cache = new WeakHashMap<>();
        String key = new String("session-123");  // heap string, not interned
        cache.put(key, "data");
        System.out.println(cache.size());  // 1

        key = null;
        System.gc();
        Thread.sleep(100);
        System.out.println(cache.size());  // likely 0
    }
}
```

### Soft References for Caching

```java
package com.example.memory;

import java.lang.ref.SoftReference;
import java.util.HashMap;
import java.util.Map;

// A simple soft-reference cache: entries are cleared only when JVM needs memory
public class SoftCache<K, V> {

    private final Map<K, SoftReference<V>> cache = new HashMap<>();

    public void put(K key, V value) {
        cache.put(key, new SoftReference<>(value));
    }

    public V get(K key) {
        SoftReference<V> ref = cache.get(key);
        if (ref == null) return null;
        V value = ref.get();
        if (value == null) {
            cache.remove(key);  // referent was collected — clean up the map entry
        }
        return value;
    }
}
```

### Phantom References for Cleanup

```java
package com.example.memory;

import java.lang.ref.PhantomReference;
import java.lang.ref.ReferenceQueue;

// PhantomReference is enqueued AFTER the object has been finalized
// and BEFORE its memory is reclaimed. Used for resource cleanup.
public class PhantomCleanupDemo {

    public static void main(String[] args) throws InterruptedException {
        ReferenceQueue<Object> queue = new ReferenceQueue<>();
        Object obj = new Object();
        PhantomReference<Object> phantom = new PhantomReference<>(obj, queue);

        System.out.println(phantom.get());  // always null — cannot access referent

        obj = null;  // remove strong reference
        System.gc();
        Thread.sleep(100);

        // Check if the phantom reference was enqueued
        if (queue.poll() != null) {
            System.out.println("Object collected — perform cleanup");
            // e.g., close a native resource that was associated with this object
        }
    }
}
```

---

## 5. Engineering Decisions

**Strong references**: the default. Use for all normal application objects.

**Soft references**: use for in-memory caches that should survive as long as memory allows. Better alternative: use an explicit cache with capacity limits (Caffeine, Guava Cache). Soft references make GC behavior hard to predict.

**Weak references**: use in maps where the entry lifetime should be tied to key liveness (`WeakHashMap`). Common in frameworks for caching per-object state without preventing GC.

**Phantom references**: use for native resource cleanup (direct memory, file handles) that must happen after the object is no longer usable. `java.lang.ref.Cleaner` (Java 9+) is a safer, modern API for the same purpose.

**Avoid `finalize()`**: deprecated in Java 9, semantically a NOP in Java 18. Use `Cleaner`, `AutoCloseable`, or `PhantomReference` instead.

---

## 6. Common Problems

**Memory leak: static collection accumulating objects**
```java
// A static map holds strong references to objects forever
static Map<String, UserSession> activeSessions = new HashMap<>();
// If sessions are never removed, they never become GC-eligible
// Fix: use an explicit eviction policy, or WeakHashMap if key liveness is the right lifecycle
```

**Memory leak: listener/callback registration without deregistration**
```java
// EventBus or observer pattern: registering a listener creates a strong reference
eventBus.subscribe(this::handleEvent);
// If this is a short-lived object, the event bus holds a strong reference → never collected
// Fix: unsubscribe when done, or use weak listeners
```

**OutOfMemoryError: Java heap space vs Metaspace**
- `Java heap space`: objects filling the heap — look for large collections, caches, or data loaded entirely into memory.
- `Metaspace`: class metadata filling Metaspace — look for class generation (reflection, dynamic proxies, Hibernate's bytecode enhancement). Set `-XX:MaxMetaspaceSize`.

**StackOverflowError diagnosis**
```java
// Look at the first repeated frame in the stack trace
// It points to the recursive call that is not terminating
```

---

## 7. Production Perspective

- **Heap dump analysis**: use `jmap -dump:format=b,file=heap.hprof <pid>` or JFR, then analyze with Eclipse MAT or IntelliJ Heap Profiler. Look for objects with unexpectedly high retained size.
- **GC logs**: always enable GC logging in production. For Java 9+: `-Xlog:gc*:file=gc.log:time,uptime:filecount=5,filesize=20m`. GC logs reveal pause frequency, collection cause, and heap pressure.
- **Off-heap memory**: tools like Redis clients (Lettuce), Netty, and Kafka use off-heap `ByteBuffer.allocateDirect()`. These are not visible in heap dumps. Monitor native memory with `-XX:NativeMemoryTracking=summary`.
- **Container memory**: set `-Xmx` to leave room for the JVM's native memory (Metaspace, code cache, thread stacks). A common rule: `-Xmx` = container limit × 0.75. Java 10+ respects container memory limits automatically via cgroup detection.

---

## 8. Related Topics

- [java-fundamentals.md](java-fundamentals.md) — Primitives on stack, objects on heap
- [wrapper-classes-and-types.md](wrapper-classes-and-types.md) — Autoboxed objects on heap
- [Module 05 — JVM Internals](../05-jvm-internals/README.md) — GC algorithms, safepoints, memory layout
- [Module 07 — Performance and Debugging](../07-performance-and-debugging/README.md) — Memory leak detection, heap dump analysis

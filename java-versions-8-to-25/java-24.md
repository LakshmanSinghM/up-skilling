# Java 24 — March 2025

Stream Gatherers and Scoped Values finalized. Virtual thread pinning fixed. Security Manager removed. AOT class loading added.

---

## Streams — Final

### Stream Gatherers (Final)

**Introduced:** Java 22 (preview) | **Status:** Final in Java 24 (JEP 485)

- **What:** `Stream.gather(Gatherer)` — a generalized intermediate stream operation for stateful, flexible transformations.

```java
import java.util.stream.Gatherers;

List<Integer> numbers = List.of(1, 2, 3, 4, 5, 6, 7, 8, 9, 10);

// Sliding window
numbers.stream()
       .gather(Gatherers.windowSliding(3))
       .forEach(System.out::println);
// [1,2,3], [2,3,4], [3,4,5], ... [8,9,10]

// Fixed window (non-overlapping batches)
numbers.stream()
       .gather(Gatherers.windowFixed(3))
       .forEach(System.out::println);
// [1,2,3], [4,5,6], [7,8,9], [10]

// Running scan (like reduce but emits intermediate results)
numbers.stream()
       .gather(Gatherers.scan(() -> 0, Integer::sum))
       .toList();
// [1, 3, 6, 10, 15, 21, 28, 36, 45, 55]

// Concurrent mapping with bounded parallelism
List<String> responses = urls.stream()
        .gather(Gatherers.mapConcurrent(10, url -> fetch(url)))
        .toList();

// Custom gatherer — group consecutive equal elements
Gatherer<Integer, ?, List<Integer>> runLengthEncode = Gatherer.ofSequential(
    ArrayList::new,
    (buffer, element, downstream) -> {
        if (buffer.isEmpty() || buffer.get(buffer.size()-1).equals(element)) {
            buffer.add(element);
            return true;
        }
        downstream.push(List.copyOf(buffer));
        buffer.clear();
        buffer.add(element);
        return true;
    },
    (buffer, downstream) -> { if (!buffer.isEmpty()) downstream.push(List.copyOf(buffer)); }
);
```

---

## Concurrency — Final

### Scoped Values (Final)

**Introduced:** Java 20 (incubator) | **Status:** Final in Java 24 (JEP 487)

```java
static final ScopedValue<String> TENANT_ID = ScopedValue.newInstance();
static final ScopedValue<User>   CURRENT_USER = ScopedValue.newInstance();

// Bind and run
ScopedValue.where(TENANT_ID, "acme-corp")
           .where(CURRENT_USER, authenticatedUser)
           .run(() -> orderService.processRequest(request));

// Read from anywhere within the bound scope
void processRequest(Request request) {
    String tenant = TENANT_ID.get();      // "acme-corp"
    User user     = CURRENT_USER.get();   // the bound user
    auditLog.write(tenant, user.id(), request.path());
}

// Rebinding in a nested scope
ScopedValue.where(CURRENT_USER, adminUser).run(() -> {
    // CURRENT_USER is adminUser here — previous binding is shadowed
    adminService.elevatedOperation();
});
// Back to original binding after scope exits

// ScopedValue.getWhere() — read without being inside the scope
// (useful for testing)
```

**Key differences from `ThreadLocal`:**

| | `ThreadLocal` | `ScopedValue` |
|---|---|---|
| Mutability | Mutable (`set()`, `remove()`) | Immutable within scope |
| Lifetime | Until `remove()` or thread end | Bounded by scope |
| Virtual thread cost | Copies per thread (high) | Shared read (low) |
| Inheritance | Opt-in via `InheritableThreadLocal` | Automatic in `StructuredTaskScope` |

---

### Structured Concurrency (Final)

**Introduced:** Java 19 (incubator) | **Status:** Final in Java 24 (JEP 480)

```java
// ShutdownOnFailure — all subtasks cancelled if one fails
try (var scope = new StructuredTaskScope.ShutdownOnFailure()) {
    var user   = scope.fork(() -> userService.get(id));
    var orders = scope.fork(() -> orderService.listByUser(id));
    var prefs  = scope.fork(() -> prefsService.get(id));

    scope.join().throwIfFailed();

    return new Dashboard(user.get(), orders.get(), prefs.get());
}

// ShutdownOnSuccess — return as soon as the fastest subtask succeeds
try (var scope = new StructuredTaskScope.ShutdownOnSuccess<Response>()) {
    scope.fork(() -> fetchFromUs());
    scope.fork(() -> fetchFromEu());

    return scope.join().result();  // whichever responds first
}
```

---

### Virtual Thread Pinning Fix

**Introduced:** Java 24 | **Status:** Final (JEP 491)

- **What:** Virtual threads can now unmount from their carrier OS thread even when inside a `synchronized` block.
- **Why:** Previously, `synchronized` pinned the virtual thread to its OS thread, preventing other virtual threads from using that OS thread while the pinned thread was blocked.

```java
// Before Java 24: synchronized + I/O pins the virtual thread to its OS thread
// This defeats the purpose of virtual threads for I/O inside synchronized

// After Java 24: this works efficiently
synchronized (lock) {
    var data = database.query("SELECT ...");  // blocks, but OS thread is free
}

// You can still use ReentrantLock for best compatibility
ReentrantLock lock = new ReentrantLock();
lock.lock();
try {
    var data = database.query("SELECT ...");
} finally {
    lock.unlock();
}
```

**Revision point:** This was one of the last significant limitations of virtual threads. Java 24 makes virtual threads safe to use even with legacy `synchronized` code that does blocking I/O.

---

## Language — Final

### Simple Source Files and Instance Main Methods (Final)

**Introduced:** Java 21 (preview) | **Status:** Final in Java 24 (JEP 495)

- **What:** Programs can be written without a class declaration. `main()` can be an instance method.

```java
// HelloWorld.java — no class needed
void main() {
    System.out.println("Hello, World!");
}

// Can use standard API
import java.util.List;

void main() {
    var names = List.of("Alice", "Bob", "Charlie");
    names.forEach(System.out::println);
}
```

---

## Language — Preview

### Primitive Types in Patterns (Preview 2)

**Introduced:** Java 23 (preview) | **Status:** Preview 2 in Java 24 (JEP 488)

```java
// Switch directly on primitive types with guards
int value = compute();
String result = switch (value) {
    case int i when i < 0  -> "negative";
    case int i when i == 0 -> "zero";
    case int i             -> "positive: " + i;
};
```

---

### Module Import Declarations (Preview 2)

**Introduced:** Java 23 (preview) | **Status:** Preview 2 in Java 24 (JEP 494)

```java
import module java.base;    // imports all of java.base's exports
import module java.sql;     // imports all of java.sql's exports

// Now use types directly without individual imports
List<String> list = new ArrayList<>();
Connection conn = DriverManager.getConnection(url);
```

---

## JVM

### Ahead-of-Time Class Loading and Linking

**Introduced:** Java 24 | **Status:** Final (JEP 483)

- **What:** The JVM can save and restore the loaded, linked, and initialized state of application classes across runs.
- **Why:** Dramatically reduces startup time by skipping class loading and linking on subsequent JVM starts.

```bash
# Training run — saves class loading state
java -XX:AOTMode=record -XX:AOTConfiguration=app.aotconf -jar app.jar

# Production run — restored state
java -XX:AOTMode=on -XX:AOTConfiguration=app.aotconf -jar app.jar
```

**Revision point:** Different from GraalVM Native Image — the JVM is still running at startup; it just skips the class loading phase for pre-warmed classes.

---

### Compact Object Headers (Experimental)

**Introduced:** Java 24 | **Status:** Experimental (JEP 450)

- **What:** Object headers are reduced from 96–128 bits to 64 bits on 64-bit JVMs.
- **Why:** Object headers are overhead for every Java object. Smaller headers = more objects fit in cache = better throughput.

```bash
java -XX:+UnlockExperimentalVMOptions -XX:+UseCompactObjectHeaders MyApp
```

---

### ZGC: Non-Generational Mode Removed

**Introduced:** Java 24 | **Status:** Final (JEP 490)

- **What:** The non-generational ZGC mode is removed. Only Generational ZGC remains.
- **Why:** Non-generational ZGC was deprecated in Java 23. The generational mode is strictly better.

---

## Security

### Security Manager Permanently Disabled

**Introduced:** Java 24 | **Status:** Final (JEP 486)

- **What:** `System.setSecurityManager()` now always throws `UnsupportedOperationException`. Security Manager is completely removed.
- **Why:** Security Manager was deprecated in Java 17. Modern security is handled at the JVM/container level (Linux cgroups, seccomp, AppArmor).

**Revision point:** Any code calling `System.getSecurityManager()` or `setSecurityManager()` must be updated.

---

## Removed

| Item | Notes |
|------|-------|
| Security Manager | Fully removed (JEP 486) |
| `sun.misc.Unsafe` memory-access methods | Removed (following deprecation in Java 23) |
| Non-generational ZGC | Removed (JEP 490) |

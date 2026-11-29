# Java 19 — September 2022

Preview of Virtual Threads and Structured Concurrency. First big step toward Project Loom.

---

## Concurrency (Preview / Incubator)

### Virtual Threads

**Introduced:** Java 19 | **Status:** Preview (JEP 425) → Final in Java 21 (JEP 444)

- **What:** Lightweight threads managed by the JVM, not the OS. Thousands (or millions) can be created without exhausting system resources.
- **Why:** Platform threads (traditional Java threads) map 1:1 to OS threads. Creating thousands of threads is expensive. Virtual threads are cheap — blocking a virtual thread blocks only the virtual thread, not the OS thread.

```java
// Create a virtual thread
Thread vThread = Thread.ofVirtual().start(() -> {
    System.out.println("Running in virtual thread: " + Thread.currentThread());
});

// Virtual thread executor — one virtual thread per task
try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
    for (int i = 0; i < 10_000; i++) {
        executor.submit(() -> {
            // This I/O block does not pin an OS thread
            var data = callExternalApi();
            processData(data);
        });
    }
}  // waits for all tasks

// Virtual threads work naturally with existing blocking APIs
// Just switch to virtual threads — no reactive programming needed
Thread.ofVirtual().name("fetcher").start(() -> {
    try (var conn = dataSource.getConnection()) {  // blocking I/O — handled efficiently
        var result = conn.prepareStatement("SELECT ...").executeQuery();
    }
});
```

**Revision point:** Virtual threads are for I/O-bound workloads. For CPU-bound tasks, use the `ForkJoinPool` or platform threads. Do not pool virtual threads — create a new one per task. Avoid `synchronized` blocks on virtual threads (use `ReentrantLock` instead) — synchronized can pin a virtual thread to an OS thread.

---

### Structured Concurrency (Incubator)

**Introduced:** Java 19 | **Status:** Incubator (JEP 428) → Preview in Java 21 → Final in Java 24

- **What:** An API (`StructuredTaskScope`) for running multiple concurrent tasks where lifecycle is tied to the enclosing scope.
- **Why:** `CompletableFuture` and `ExecutorService` have no built-in task lifecycle — a failed subtask does not automatically cancel siblings. Structured concurrency ensures all subtasks complete (or are cancelled) before the scope exits.

```java
// Requires --enable-preview in Java 19
try (var scope = new StructuredTaskScope.ShutdownOnFailure()) {
    // Fork subtasks
    Subtask<User>  userTask   = scope.fork(() -> fetchUser(id));
    Subtask<Order> orderTask  = scope.fork(() -> fetchLatestOrder(id));

    scope.join();           // wait for all tasks to complete
    scope.throwIfFailed();  // propagate exception if any task failed

    // All succeeded — both results are available
    return new UserDashboard(userTask.get(), orderTask.get());
}
// If fetchUser throws: fetchLatestOrder is automatically cancelled
// Scope ensures no subtask outlives the try block
```

---

## Language

### Record Patterns (Preview)

**Introduced:** Java 19 | **Status:** Preview (JEP 405) → Final in Java 21 (JEP 440)

- **What:** Deconstruct a record in a pattern — extract record components directly in a pattern match.
- **Why:** Eliminates manual component extraction after an `instanceof` check on a record.

```java
record Point(int x, int y) {}
record Line(Point start, Point end) {}

Object obj = new Point(3, 4);

// Before record patterns
if (obj instanceof Point p) {
    int x = p.x();
    int y = p.y();
    System.out.println(x + ", " + y);
}

// Java 19+ record pattern — destructures directly
if (obj instanceof Point(int x, int y)) {
    System.out.println(x + ", " + y);  // x and y extracted directly
}

// Nested record pattern
Object line = new Line(new Point(0, 0), new Point(5, 5));
if (line instanceof Line(Point(int x1, int y1), Point(int x2, int y2))) {
    System.out.println("Length: " + Math.sqrt(Math.pow(x2-x1,2) + Math.pow(y2-y1,2)));
}
```

---

### Pattern Matching for switch — Preview 3

**Introduced:** Java 17 (preview) | **Status:** Preview 3 in Java 19 (JEP 427)

Refined guarded patterns using `when` keyword:

```java
// Java 19: "when" guards replace "&&" in guards
Object obj = getValue();
String description = switch (obj) {
    case Integer i when i > 0  -> "positive: " + i;
    case Integer i when i < 0  -> "negative: " + i;
    case Integer i             -> "zero";
    case String s when s.isBlank() -> "blank string";
    case String s              -> "string: " + s;
    case null                  -> "null";
    default                    -> "other";
};
```

---

## Foreign APIs

### Foreign Function & Memory API (Preview)

**Introduced:** Java 17 (incubator) | **Status:** Preview in Java 19 (JEP 424) → Final in Java 22

- **What:** Safe, structured access to native memory and foreign functions (C libraries) without JNI.

```java
// Java 19 preview (API may change)
try (Arena arena = Arena.openConfined()) {
    MemorySegment str = arena.allocateUtf8String("Hello from Java!");
    // call native function with this string
}
```

> See Java 22 for the stable, final API.

---

## JVM

### Linux/RISC-V Port

**Introduced:** Java 19 | **Status:** Final (JEP 422)

- **What:** Java 19 adds a port for the RISC-V architecture on Linux.
- **Why:** RISC-V is a growing open-source ISA used in embedded systems and IoT.

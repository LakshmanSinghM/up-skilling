# Java 9 — September 2017

Modularization, REPL, and several quality-of-life improvements. The least-adopted major Java release due to module system complexity.

---

## Module System (JPMS)

### Java Platform Module System (Jigsaw)

**Introduced:** Java 9 | **Status:** Final

- **What:** A module is a named, self-describing collection of packages with explicit dependencies and exports. Declared in `module-info.java`.
- **Why:** Encapsulates JDK internals, enables smaller runtime images, and enforces clear dependency boundaries.

```java
// module-info.java
module com.example.orders {
    requires java.sql;              // depends on java.sql module
    requires spring.context;        // depends on Spring
    exports com.example.orders.api; // only this package is visible outside
    opens com.example.orders.model; // allows reflection (for frameworks)
}
```

**Revision point:** Most application code does not use JPMS modules directly — framework classpath mode is still common. The impact is felt indirectly: `--add-opens` flags are needed when frameworks use deep reflection on JDK internals (e.g., Hibernate, Spring before 5.3+).

---

## JShell (REPL)

### JShell

**Introduced:** Java 9 | **Status:** Final

- **What:** An interactive Read-Eval-Print Loop (REPL) for Java.
- **Why:** Experiment with Java expressions without writing a full class and compiling.

```
$ jshell
jshell> int x = 10;
x ==> 10
jshell> x * 2
$2 ==> 20
jshell> var list = List.of("a", "b", "c")
list ==> [a, b, c]
```

**Revision point:** JShell is a developer tool, not for production. Useful for quickly testing API behavior or algorithm prototypes.

---

## Interface Private Methods

### Private Methods in Interfaces

**Introduced:** Java 9 | **Status:** Final

- **What:** Interfaces can now have `private` and `private static` methods.
- **Why:** Allows `default` methods to share common logic without exposing it as `public default`.

```java
interface PaymentProcessor {

    default void processCard(String card) {
        log("Processing card: " + mask(card));
        // actual processing...
    }

    default void processUPI(String upi) {
        log("Processing UPI: " + upi);
        // actual processing...
    }

    private void log(String message) {         // shared helper — not visible outside
        System.out.println("[PAY] " + message);
    }

    private static String mask(String card) {  // static helper
        return "****" + card.substring(card.length() - 4);
    }
}
```

**Revision point:** Private interface methods are not inherited by implementing classes. They exist purely as internal helpers for `default` and `static` methods within the interface.

---

## Collection Factory Methods

### Immutable Collection Factories

**Introduced:** Java 9 | **Status:** Final

- **What:** `List.of()`, `Set.of()`, `Map.of()`, `Map.entry()` create compact, immutable collections.
- **Why:** Replaces `Collections.unmodifiableList(Arrays.asList(...))` with clean, concise syntax.

```java
// List — ordered, allows duplicates, immutable
List<String> colors = List.of("red", "green", "blue");

// Set — unordered, no duplicates, immutable
Set<String> roles = Set.of("ADMIN", "USER", "MODERATOR");

// Map — up to 10 entries via Map.of(), more via Map.ofEntries()
Map<String, Integer> scores = Map.of(
    "Alice", 95,
    "Bob",   87
);

// More than 10 entries
Map<String, Integer> big = Map.ofEntries(
    Map.entry("Alice", 95),
    Map.entry("Bob", 87),
    Map.entry("Charlie", 72)
    // ... more entries
);

// These throw UnsupportedOperationException on mutation
colors.add("yellow"); // throws!
```

**Revision point:** `Set.of()` and `Map.of()` throw `IllegalArgumentException` on duplicate keys/elements. Order of `Set.of()` and `Map.of()` iteration is **not guaranteed**. `null` values are not allowed — throws `NullPointerException`.

---

## Stream API Enhancements

### Stream.takeWhile() and dropWhile()

**Introduced:** Java 9 | **Status:** Final

- **What:** `takeWhile` takes elements while a predicate is true; `dropWhile` skips while predicate is true.
- **Why:** Efficient for ordered streams where you want a prefix or suffix based on a condition.

```java
// takeWhile: take elements until condition becomes false
List<Integer> result = Stream.of(1, 2, 3, 4, 5, 1, 2)
        .takeWhile(n -> n < 4)
        .collect(Collectors.toList());
// [1, 2, 3] — stops at 4, does not continue

// dropWhile: skip elements until condition becomes false
List<Integer> result2 = Stream.of(1, 2, 3, 4, 5)
        .dropWhile(n -> n < 3)
        .collect(Collectors.toList());
// [3, 4, 5]
```

**Revision point:** `takeWhile` and `dropWhile` are only predictable on ordered streams. On unordered streams (like `Set`), behavior is nondeterministic.

---

### Stream.iterate() with Predicate

**Introduced:** Java 9 | **Status:** Final

- **What:** A new overload of `Stream.iterate()` that accepts a predicate to terminate the stream.
- **Why:** Java 8's `iterate()` was infinite — you had to `limit()` it manually.

```java
// Java 8: infinite stream, needs limit
Stream.iterate(0, n -> n + 1).limit(10)...

// Java 9: finite stream with termination predicate
Stream.iterate(0, n -> n < 10, n -> n + 1)
      .forEach(System.out::println);  // 0 to 9

// Practical example: traverse a tree
Stream.iterate(node, n -> n.parent != null, n -> n.parent)
      .forEach(n -> System.out.println(n.name));
```

---

### Stream.ofNullable()

**Introduced:** Java 9 | **Status:** Final

- **What:** Returns a stream of zero or one element. Empty if the value is null, singleton if non-null.
- **Why:** Clean handling of nullable values in stream pipelines.

```java
// Without ofNullable
Stream<String> s = value != null ? Stream.of(value) : Stream.empty();

// With ofNullable
Stream<String> s = Stream.ofNullable(value);

// Practical: flatten nullable lists
List<List<String>> nested = List.of(List.of("a","b"), null, List.of("c"));
List<String> flat = nested.stream()
        .flatMap(list -> Stream.ofNullable(list).flatMap(Collection::stream))
        .collect(Collectors.toList());
```

---

## Optional Enhancements

### Optional.ifPresentOrElse(), or(), stream()

**Introduced:** Java 9 | **Status:** Final

```java
Optional<User> user = findUser(id);

// ifPresentOrElse: handle both cases in one call
user.ifPresentOrElse(
    u -> System.out.println("Found: " + u.name()),
    () -> System.out.println("User not found")
);

// or(): provide an alternative Optional if empty
Optional<User> fallback = user.or(() -> findInCache(id));

// stream(): convert Optional to a Stream (0 or 1 element)
// Useful for flatMapping
List<Optional<User>> optionals = List.of(findUser(1L), findUser(2L));
List<User> users = optionals.stream()
        .flatMap(Optional::stream)  // filters out empty optionals
        .collect(Collectors.toList());
```

**Revision point:** `Optional.stream()` is especially useful with `flatMap` to filter out absent values from a list of Optionals.

---

## HTTP/2 Client (Incubator)

### HTTP Client API

**Introduced:** Java 9 | **Status:** Incubator (`jdk.incubator.http`) → Final in Java 11

- **What:** A new HTTP client supporting HTTP/1.1, HTTP/2, and WebSocket. Replaces `HttpURLConnection`.
- **Why:** `HttpURLConnection` has an outdated, verbose API with no async support.

> See Java 11 for the final, stable version.

---

## Process API

### Process API Updates

**Introduced:** Java 9 | **Status:** Final

- **What:** Enhanced `Process` and `ProcessHandle` APIs for managing and inspecting OS processes.
- **Why:** Java 8 had limited process inspection capabilities.

```java
// Get current process info
ProcessHandle current = ProcessHandle.current();
System.out.println(current.pid());           // process ID
System.out.println(current.info().command()); // Optional<String>

// List all processes
ProcessHandle.allProcesses()
        .filter(p -> p.info().command().isPresent())
        .forEach(p -> System.out.println(p.pid() + " " + p.info().command().get()));

// Start a process and get its handle
ProcessBuilder pb = new ProcessBuilder("ls", "-la");
Process process = pb.start();
ProcessHandle handle = process.toHandle();
handle.onExit().thenAccept(ph -> System.out.println("Process exited: " + ph.pid()));
```

---

## Stack-Walking API

### Stack Walker

**Introduced:** Java 9 | **Status:** Final

- **What:** A lazy, efficient API for inspecting the current thread's call stack.
- **Why:** `Thread.getStackTrace()` captures the full stack eagerly, which is expensive. `StackWalker` is lazy.

```java
// Get the immediate caller's class
Class<?> callerClass = StackWalker.getInstance(StackWalker.Option.RETAIN_CLASS_REFERENCE)
        .getCallerClass();

// Walk frames lazily
StackWalker.getInstance().walk(frames ->
    frames.filter(f -> f.getClassName().startsWith("com.example"))
          .limit(5)
          .collect(Collectors.toList())
);
```

---

## Reactive Streams (Flow API)

### java.util.concurrent.Flow

**Introduced:** Java 9 | **Status:** Final

- **What:** Standard interfaces for Reactive Streams: `Publisher`, `Subscriber`, `Subscription`, `Processor`.
- **Why:** Provides a standard for interop between reactive libraries (Project Reactor, RxJava).

```java
// These are the 4 interfaces — typically implemented by libraries, not application code
Flow.Publisher<String>   publisher;
Flow.Subscriber<String>  subscriber;
Flow.Subscription        subscription;
Flow.Processor<String, Integer> processor;
```

**Revision point:** `java.util.concurrent.Flow` defines the interfaces only. Use Project Reactor or RxJava for actual implementation. Spring WebFlux uses Project Reactor which is compatible with Flow.

---

## Multi-Release JARs

### Multi-Release JAR Files

**Introduced:** Java 9 | **Status:** Final

- **What:** A JAR can contain multiple versions of a class for different Java runtime versions.
- **Why:** Library authors can use newer Java APIs while maintaining compatibility with older runtimes.

```
META-INF/
    MANIFEST.MF (Multi-Release: true)
    versions/
        11/
            com/example/FastImpl.class  ← used on Java 11+
        17/
            com/example/FastImpl.class  ← used on Java 17+
com/
    example/
        FastImpl.class  ← fallback for Java 8+
```

---

## VarHandles

### VarHandles

**Introduced:** Java 9 | **Status:** Final

- **What:** A typed reference to a variable (field, array element) supporting atomic and memory-ordered operations.
- **Why:** Replaces `sun.misc.Unsafe` for atomic field access in framework/library code.

```java
class Counter {
    volatile int count;

    static final VarHandle COUNT;
    static {
        try {
            COUNT = MethodHandles.lookup()
                    .findVarHandle(Counter.class, "count", int.class);
        } catch (NoSuchFieldException | IllegalAccessException e) {
            throw new ExceptionInInitializerError(e);
        }
    }

    void increment() {
        COUNT.getAndAdd(this, 1);  // atomic increment
    }
}
```

**Revision point:** `VarHandle` is for framework/library authors, not application code. Use `AtomicInteger` / `AtomicReference` in application code.

---

## JVM and GC

### G1 as Default GC

**Introduced:** Java 9 | **Status:** Final

- **What:** G1 (Garbage-First) GC became the default, replacing the Parallel GC.
- **Why:** G1 provides better latency for most workloads. Parallel GC optimized for throughput at the cost of pauses.

**Revision point:** G1 targets predictable pause times. Configure `MaxGCPauseMillis` target (default 200ms). For low-latency needs, use ZGC (Java 15+).

---

### Compact Strings

**Introduced:** Java 9 | **Status:** Final

- **What:** `String` internally uses a `byte[]` with a 1-byte encoding (Latin-1) for ASCII strings, and 2-byte UTF-16 only when needed.
- **Why:** Reduces memory usage by ~50% for ASCII-heavy applications (most Java backends).
- **Example:** No code change — fully transparent to developers.

**Revision point:** Enabled by default. Disable with `-XX:-CompactStrings` (not recommended). Most REST API strings (JSON keys, English text) benefit from this.

---

### Unified JVM Logging

**Introduced:** Java 9 | **Status:** Final

- **What:** A unified `-Xlog` option for all JVM component logging (GC, class loading, etc.).
- **Why:** Replaced inconsistent per-component logging flags.

```bash
# Log GC activity to a file with timestamps
java -Xlog:gc*:file=gc.log:time,uptime:filecount=5,filesize=20m MyApp

# Log class loading and GC
java -Xlog:class+load=info,gc=debug MyApp
```

---

## @Deprecated Enhancements

**Introduced:** Java 9 | **Status:** Final

- **What:** `@Deprecated` now has two new attributes: `since` (version string) and `forRemoval` (boolean).

```java
@Deprecated(since = "9", forRemoval = true)
public void oldMethod() { ... }
```

**Revision point:** `forRemoval = true` causes stronger compiler warnings than plain `@Deprecated`. Tools and IDEs treat these differently.

---

## Deprecated / Removed

| Item | Status | Notes |
|------|--------|-------|
| Applet API | Deprecated (`forRemoval=true`) | Removed in Java 17 |
| `java.util.Observer` / `Observable` | Deprecated | No replacement — use Reactive Streams or EventBus |
| `Thread.stop()`, `Thread.suspend()` | Long deprecated | Still present but permanently broken |

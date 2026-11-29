# Java 21 — September 2023 (LTS)

The most significant LTS since Java 8. Virtual Threads finalized. Pattern matching finalized. Sequenced Collections. The new production baseline.

---

## Concurrency — Final

### Virtual Threads (Final)

**Introduced:** Java 19 (preview) | **Status:** Final in Java 21 (JEP 444)

- **What:** Lightweight JVM-managed threads. Millions can run concurrently. Blocking a virtual thread releases the underlying OS thread.
- **Why:** Enables high-throughput I/O-bound applications using simple, synchronous, blocking code — without reactive programming complexity.

```java
// 1. Simple virtual thread
Thread.ofVirtual().name("fetcher-1").start(() -> {
    var data = httpClient.send(request, ...);  // blocking — OS thread released
    process(data);
});

// 2. Virtual thread executor — preferred for task submission
try (ExecutorService executor = Executors.newVirtualThreadPerTaskExecutor()) {
    List<Future<String>> futures = IntStream.range(0, 10_000)
            .mapToObj(i -> executor.submit(() -> fetchUser(i)))
            .toList();

    for (Future<String> f : futures) {
        System.out.println(f.get());
    }
}

// 3. Spring Boot — enable virtual threads for Tomcat
// application.properties:
// spring.threads.virtual.enabled=true

// 4. ThreadFactory for virtual threads
ThreadFactory factory = Thread.ofVirtual().name("worker-", 0).factory();
ExecutorService exec = Executors.newThreadPerTaskExecutor(factory);

// 5. Inspect virtual threads
Thread vt = Thread.ofVirtual().unstarted(() -> {});
System.out.println(vt.isVirtual());  // true
```

**Rules for virtual threads:**
- Do NOT pool virtual threads — create one per task.
- Do NOT use `synchronized` on operations that do blocking I/O — use `ReentrantLock` instead (synchronized can pin the virtual thread to its carrier).
- Virtual threads work with existing blocking JDBC, HTTP, file I/O — no code change needed.
- CPU-bound tasks: still use `ForkJoinPool` or platform thread pools.

**Revision point:** Virtual threads are the most impactful Java feature since lambdas. They allow you to write straightforward sequential code that scales like reactive code.

---

### Structured Concurrency (Preview)

**Introduced:** Java 19 (incubator) | **Status:** Preview in Java 21 (JEP 453) → Final in Java 24

- **What:** `StructuredTaskScope` ties the lifecycle of subtasks to a scope — if one fails, siblings are cancelled; all complete before the scope exits.

```java
// ShutdownOnFailure: cancel all if any subtask fails
try (var scope = new StructuredTaskScope.ShutdownOnFailure()) {
    var userTask    = scope.fork(() -> userService.findById(id));
    var addressTask = scope.fork(() -> addressService.findByUserId(id));

    scope.join().throwIfFailed();

    return new UserProfile(userTask.get(), addressTask.get());
}

// ShutdownOnSuccess: return as soon as any subtask succeeds
try (var scope = new StructuredTaskScope.ShutdownOnSuccess<Response>()) {
    scope.fork(() -> fetchFromPrimary());
    scope.fork(() -> fetchFromReplica());

    return scope.join().result();  // returns whichever finishes first
}
```

---

### Scoped Values (Preview)

**Introduced:** Java 20 (incubator) | **Status:** Preview in Java 21 (JEP 446) → Final in Java 24

```java
static final ScopedValue<User> CURRENT_USER   = ScopedValue.newInstance();
static final ScopedValue<String> REQUEST_ID   = ScopedValue.newInstance();

// Bind values for a scope — immutable within the scope
ScopedValue
    .where(CURRENT_USER, authenticatedUser)
    .where(REQUEST_ID, UUID.randomUUID().toString())
    .run(() -> {
        auditService.log(REQUEST_ID.get(), "Request started");
        orderService.createOrder(request);  // can read CURRENT_USER anywhere here
    });

// Rebind in a nested scope
ScopedValue.where(CURRENT_USER, adminUser).run(() -> {
    // Admin context — CURRENT_USER is adminUser here
    adminService.performAction();
});
// Back to original CURRENT_USER value here
```

---

## Language — Final

### Record Patterns (Final)

**Introduced:** Java 19 (preview) | **Status:** Final in Java 21 (JEP 440)

```java
record Point(int x, int y) {}
record Rect(Point topLeft, Point bottomRight) {}

// Simple record pattern
Object obj = new Point(1, 2);
if (obj instanceof Point(int x, int y)) {
    System.out.println(x + ", " + y);  // 1, 2
}

// Nested record pattern — destructures deeply
Object shape = new Rect(new Point(0, 0), new Point(10, 10));
if (shape instanceof Rect(Point(int x1, int y1), Point(int x2, int y2))) {
    System.out.printf("Width=%d, Height=%d%n", x2 - x1, y2 - y1);
}

// In switch (combined with pattern switch)
double area(Shape shape) {
    return switch (shape) {
        case Circle(double r)              -> Math.PI * r * r;
        case Rect(Point(int x1,int y1), Point(int x2,int y2))
                                           -> (double)(x2-x1) * (y2-y1);
        default                            -> 0;
    };
}
```

---

### Pattern Matching for switch (Final)

**Introduced:** Java 17 (preview) | **Status:** Final in Java 21 (JEP 441)

```java
// Full switch on types with guards
sealed interface ApiResponse permits Success, Failure, Empty {}
record Success(String body, int statusCode) implements ApiResponse {}
record Failure(String error, int statusCode) implements ApiResponse {}
record Empty() implements ApiResponse {}

String process(ApiResponse response) {
    return switch (response) {
        case Success s when s.statusCode() == 200 -> "OK: " + s.body();
        case Success s                            -> "Success " + s.statusCode();
        case Failure f when f.statusCode() == 404 -> "Not Found";
        case Failure f                            -> "Error: " + f.error();
        case Empty()                              -> "No content";
        // No default — sealed interface, all cases covered
    };
}

// Null handling in switch
String describe(Object obj) {
    return switch (obj) {
        case null      -> "null value";
        case Integer i -> "integer: " + i;
        case String s  -> "string: " + s;
        default        -> "other";
    };
}
```

---

## Collections

### Sequenced Collections

**Introduced:** Java 21 | **Status:** Final (JEP 431)

- **What:** Three new interfaces added to the JCF hierarchy: `SequencedCollection`, `SequencedSet`, `SequencedMap`. Provide first/last element access and a reversed view.
- **Why:** No standard way to access the first or last element of a `List`, `LinkedHashSet`, or `LinkedHashMap`. Each collection had different idioms.

```java
// New interface methods — available on List, Deque, LinkedHashSet, LinkedHashMap, etc.
List<String> list = new ArrayList<>(List.of("a", "b", "c"));

// New methods from SequencedCollection:
list.getFirst();         // "a" — replaces list.get(0)
list.getLast();          // "c" — replaces list.get(list.size() - 1)
list.addFirst("z");      // adds to front
list.addLast("x");       // adds to end
list.removeFirst();      // removes and returns first
list.removeLast();       // removes and returns last
list.reversed();         // returns a reversed VIEW (live)

// Works on LinkedHashSet
SequencedSet<String> set = new LinkedHashSet<>(Set.of("x","y","z"));
set.getFirst();
set.getLast();

// Works on LinkedHashMap
SequencedMap<String, Integer> map = new LinkedHashMap<>();
map.put("a", 1); map.put("b", 2); map.put("c", 3);
map.firstEntry();    // Map.Entry<"a", 1>
map.lastEntry();     // Map.Entry<"c", 3>
map.pollFirstEntry();
map.pollLastEntry();
map.reversed();      // reversed view
```

**Revision point:** `list.getFirst()` throws `NoSuchElementException` on empty collections (not `IndexOutOfBoundsException`). `reversed()` returns a live view — mutations on the original are reflected.

---

## Language — Preview

### String Templates (Preview)

**Introduced:** Java 21 | **Status:** Preview (JEP 430) — **withdrawn in Java 23**

- **What:** Template expressions for string interpolation with built-in SQL injection / format safety.

```java
// Java 21 preview (this feature was later withdrawn — do not use in production)
String name = "Alice";
int age = 30;

String msg = STR."Hello \{name}, you are \{age} years old.";
// "Hello Alice, you are 30 years old."

// SQL template processor (safe — parameterizes automatically)
String query = SQL."SELECT * FROM users WHERE name = \{name}";
```

> **Note:** String Templates were withdrawn after Java 21 preview. They did not finalize. Do not use them.

---

### Unnamed Classes and Instance Main Methods (Preview)

**Introduced:** Java 21 | **Status:** Preview (JEP 445) → Final in Java 24 (as "Implicitly Declared Classes")

- **What:** A Java program can be written without explicitly declaring a class. `main()` can be an instance method with no `String[]` parameter.
- **Why:** Reduces onboarding friction for beginners. Useful for short scripts.

```java
// Java 21 preview — no class declaration needed
void main() {
    System.out.println("Hello, World!");
}
```

---

### Unnamed Patterns and Variables (Preview)

**Introduced:** Java 21 | **Status:** Preview (JEP 443) → Final in Java 22 (JEP 456)

- **What:** Use `_` for a pattern or variable you do not need.

```java
// Unnamed variable in catch (you must catch but don't use the exception)
try {
    riskyOperation();
} catch (IOException _) {
    // ignore IO errors
}

// Unnamed pattern — match a type but don't bind
switch (shape) {
    case Circle c           -> processCircle(c);
    case Rectangle _        -> System.out.println("Rectangle — not handled");
    default                 -> {}
}

// Unnamed variable in for-each
for (var _ : list) {
    count++;  // count elements without caring about the element
}
```

---

## GC

### Generational ZGC

**Introduced:** Java 21 | **Status:** Experimental (JEP 439) → Default in Java 23

- **What:** ZGC now has a generational mode — separate young and old generations, allowing more frequent collection of short-lived objects.
- **Why:** Standard GC wisdom: most objects die young. Generational collection improves throughput.

```bash
# Java 21: opt-in
java -XX:+UseZGC -XX:+ZGenerational MyApp

# Java 23: Generational ZGC is the default
java -XX:+UseZGC MyApp  # generational by default in Java 23+
```

---

## Summary: Java 21 as the New Production Baseline

| Feature | Available from Java 21 |
|---------|----------------------|
| Virtual Threads | ✅ Final |
| Record Patterns | ✅ Final |
| Pattern switch | ✅ Final |
| Sealed Classes | ✅ Final (since Java 17) |
| Records | ✅ Final (since Java 16) |
| Text Blocks | ✅ Final (since Java 15) |
| Switch Expressions | ✅ Final (since Java 14) |
| Sequenced Collections | ✅ Final |
| Pattern instanceof | ✅ Final (since Java 16) |
| Structured Concurrency | Preview — final in Java 24 |
| Scoped Values | Preview — final in Java 24 |

# Java 8 — March 2014 (LTS)

The most transformative Java release. Introduced functional programming, the new Date/Time API, and dramatically reduced boilerplate.

---

## Language Features

### Lambda Expressions

**Introduced:** Java 8 | **Status:** Final

- **What:** Anonymous functions that implement a functional interface inline.
- **Why:** Eliminates anonymous inner class boilerplate; enables functional-style programming.

```java
// Before Java 8
Runnable r = new Runnable() {
    @Override public void run() { System.out.println("Running"); }
};

// Java 8+
Runnable r = () -> System.out.println("Running");

List<String> names = Arrays.asList("Bob", "Alice", "Charlie");
names.sort((a, b) -> a.compareTo(b));
```

**Revision point:** A lambda can only be used where the target type is a functional interface (exactly one abstract method).

---

### Functional Interfaces

**Introduced:** Java 8 | **Status:** Final

- **What:** Interfaces with exactly one abstract method. Annotated with `@FunctionalInterface`.
- **Why:** Provides type-safe targets for lambdas and method references.

```java
@FunctionalInterface
interface Validator<T> {
    boolean validate(T value);
}

Validator<String> notEmpty = s -> !s.isBlank();
System.out.println(notEmpty.validate("hello")); // true
```

**Key built-in functional interfaces in `java.util.function`:**

| Interface | Signature | Use |
|-----------|-----------|-----|
| `Function<T,R>` | `R apply(T t)` | Transform T to R |
| `Predicate<T>` | `boolean test(T t)` | Test a condition |
| `Consumer<T>` | `void accept(T t)` | Consume without returning |
| `Supplier<T>` | `T get()` | Produce a value |
| `BiFunction<T,U,R>` | `R apply(T t, U u)` | Two inputs, one output |
| `UnaryOperator<T>` | `T apply(T t)` | Transform T to same T |
| `BinaryOperator<T>` | `T apply(T t, T u)` | Combine two T into T |

**Revision point:** `@FunctionalInterface` is optional but recommended — it causes a compile error if the interface accidentally has more than one abstract method.

---

### Method References

**Introduced:** Java 8 | **Status:** Final

- **What:** Shorthand syntax for lambdas that simply call an existing method.
- **Why:** More readable than `x -> SomeClass.method(x)`.

```java
// 4 types of method references
List<String> names = Arrays.asList("alice", "bob");

// 1. Static method reference
names.forEach(System.out::println);              // Consumer<String>

// 2. Instance method on arbitrary instance of a type
names.stream().map(String::toUpperCase);         // "ALICE", "BOB"

// 3. Instance method on a specific instance
String prefix = "Hello, ";
names.stream().map(prefix::concat);              // "Hello, alice", "Hello, bob"

// 4. Constructor reference
names.stream().map(StringBuilder::new);          // new StringBuilder(name)
```

**Revision point:** `ClassName::method` for static or arbitrary-instance; `instance::method` for a specific instance; `ClassName::new` for constructors.

---

### Default Methods in Interfaces

**Introduced:** Java 8 | **Status:** Final

- **What:** Interfaces can now have concrete method implementations using the `default` keyword.
- **Why:** Allows adding new methods to interfaces without breaking all existing implementations.

```java
interface Collection<E> {
    // existing abstract methods...

    default void forEach(Consumer<? super E> action) {
        for (E e : this) action.accept(e);
    }
}
```

**Revision point:** If a class implements two interfaces that both define the same `default` method, the class must override it to resolve the conflict.

---

### Static Methods in Interfaces

**Introduced:** Java 8 | **Status:** Final

- **What:** Interfaces can declare `static` methods with implementation.
- **Why:** Allows utility methods to be co-located with the interface instead of a companion class.

```java
interface Validator<T> {
    boolean validate(T value);

    static Validator<String> nonEmpty() {
        return s -> s != null && !s.isBlank();
    }
}

Validator<String> v = Validator.nonEmpty();
```

**Revision point:** Interface static methods are not inherited by implementing classes or sub-interfaces.

---

### Repeatable Annotations

**Introduced:** Java 8 | **Status:** Final

- **What:** The same annotation type can be applied multiple times to the same declaration.
- **Why:** Removes the need for a container annotation workaround.

```java
@Repeatable(Schedules.class)
@interface Schedule { String day(); }

@interface Schedules { Schedule[] value(); }

@Schedule(day = "MON")
@Schedule(day = "FRI")
class ReportJob {}
```

**Revision point:** The annotation must be annotated with `@Repeatable(ContainerAnnotation.class)`, and the container annotation must exist.

---

### Type Annotations

**Introduced:** Java 8 | **Status:** Final

- **What:** Annotations can now be applied to any type use (not just declarations).
- **Why:** Enables pluggable type systems (e.g., Checker Framework for null safety).

```java
@NonNull String name = "Alice";
List<@NonNull String> names = new ArrayList<>();
```

**Revision point:** Type annotations do not affect runtime behavior — they are for static analysis tools.

---

## Stream API

### Stream API

**Introduced:** Java 8 | **Status:** Final

- **What:** A declarative, lazy, pipeline-based API for processing sequences of elements.
- **Why:** Replaces verbose loops with expressive, composable operations. Supports parallel processing.

```java
List<String> names = List.of("Alice", "Bob", "Charlie", "Anna");

// Filter → map → collect
List<String> result = names.stream()
        .filter(n -> n.startsWith("A"))
        .map(String::toUpperCase)
        .sorted()
        .collect(Collectors.toList());
// [ALICE, ANNA]

// Aggregate
long count = names.stream()
        .filter(n -> n.length() > 3)
        .count();

// Reduce
int totalLength = names.stream()
        .mapToInt(String::length)
        .sum();

// Parallel stream — uses ForkJoinPool
long parallelCount = names.parallelStream()
        .filter(n -> n.startsWith("A"))
        .count();
```

**Key terminal operations:** `collect`, `count`, `findFirst`, `findAny`, `anyMatch`, `allMatch`, `noneMatch`, `reduce`, `forEach`, `toArray`, `min`, `max`.

**Key intermediate operations:** `filter`, `map`, `flatMap`, `distinct`, `sorted`, `limit`, `skip`, `peek`.

**Revision point:** Streams are lazy — intermediate operations are only evaluated when a terminal operation is called. A stream can only be consumed once.

---

### Collectors

**Introduced:** Java 8 | **Status:** Final

- **What:** Factory class providing common `Collector` implementations for stream terminal operations.
- **Why:** Provides grouping, partitioning, joining, and statistical aggregation out of the box.

```java
List<Order> orders = List.of(
    new Order("Alice", 100.0, "PAID"),
    new Order("Bob",   200.0, "PENDING"),
    new Order("Alice", 50.0,  "PAID")
);

// Group by customer
Map<String, List<Order>> byCustomer = orders.stream()
        .collect(Collectors.groupingBy(Order::customer));

// Count per customer
Map<String, Long> countByCustomer = orders.stream()
        .collect(Collectors.groupingBy(Order::customer, Collectors.counting()));

// Sum amount per customer
Map<String, Double> totalByCustomer = orders.stream()
        .collect(Collectors.groupingBy(
            Order::customer,
            Collectors.summingDouble(Order::amount)));

// Partition by condition
Map<Boolean, List<Order>> paidVsUnpaid = orders.stream()
        .collect(Collectors.partitioningBy(o -> "PAID".equals(o.status())));

// Join strings
String names = orders.stream()
        .map(Order::customer)
        .collect(Collectors.joining(", ", "[", "]"));
// [Alice, Bob, Alice]

record Order(String customer, double amount, String status) {}
```

**Revision point:** `groupingBy` returns a `Map<K, List<V>>` by default. Chain a downstream collector as the second argument to aggregate further.

---

### Primitive Streams

**Introduced:** Java 8 | **Status:** Final

- **What:** Specialized streams for `int`, `long`, and `double` to avoid boxing overhead.
- **Why:** Performance-critical numeric processing without `Integer`/`Long` allocation.

```java
int[] numbers = {1, 2, 3, 4, 5};

IntStream.of(numbers).sum();             // 15
IntStream.range(0, 5).average();         // OptionalDouble[2.0]
IntStream.rangeClosed(1, 100).sum();     // 5050

LongStream.range(0L, 1_000_000L).parallel().sum();

// Convert to boxed stream
Stream<Integer> boxed = IntStream.of(1, 2, 3).boxed();
```

**Revision point:** `IntStream.range(a, b)` is exclusive of b; `IntStream.rangeClosed(a, b)` is inclusive of b.

---

## Optional

### Optional\<T\>

**Introduced:** Java 8 | **Status:** Final

- **What:** A container that may or may not hold a non-null value. Alternative to returning `null`.
- **Why:** Forces callers to handle the absent case explicitly, reducing NullPointerExceptions.

```java
Optional<User> user = userRepository.findById(id);

// Safe get
String name = user.map(User::name).orElse("Unknown");

// Or throw
User u = user.orElseThrow(() -> new UserNotFoundException(id));

// Conditional action
user.ifPresent(u -> sendWelcomeEmail(u.email()));

// Chain
Optional<String> email = Optional.ofNullable(request.getEmail())
        .filter(e -> e.contains("@"))
        .map(String::toLowerCase);
```

**Revision point:** Never call `optional.get()` without first checking `isPresent()`. Prefer `orElse`, `orElseGet`, `orElseThrow`, or `map` chains. Do not use `Optional` as a field type or method parameter — only as a return type.

---

## Date and Time API

### java.time API (JSR 310)

**Introduced:** Java 8 | **Status:** Final

- **What:** A complete, immutable, thread-safe Date/Time library in `java.time`.
- **Why:** `java.util.Date` and `Calendar` were mutable, not thread-safe, and had confusing APIs.

```java
// Local date/time — no timezone
LocalDate today = LocalDate.now();              // 2024-01-15
LocalDate birthday = LocalDate.of(1990, 6, 15);
LocalTime now = LocalTime.of(14, 30, 0);
LocalDateTime dt = LocalDateTime.now();

// Date arithmetic
LocalDate nextWeek = today.plusWeeks(1);
LocalDate lastMonth = today.minusMonths(1);
long daysBetween = ChronoUnit.DAYS.between(birthday, today);

// Timezone-aware
ZonedDateTime zdt = ZonedDateTime.now(ZoneId.of("Asia/Kolkata"));
Instant instant = Instant.now();  // machine-readable timestamp
OffsetDateTime odt = OffsetDateTime.now(ZoneOffset.of("+05:30"));

// Duration and Period
Duration d = Duration.between(LocalTime.of(9, 0), LocalTime.of(17, 30)); // 8h30m
Period p = Period.between(birthday, today);  // X years, Y months, Z days

// Formatting
DateTimeFormatter fmt = DateTimeFormatter.ofPattern("dd-MM-yyyy HH:mm");
String formatted = dt.format(fmt);           // "15-01-2024 14:30"
LocalDate parsed = LocalDate.parse("2024-01-15");
```

**Revision point:** All `java.time` objects are immutable — operations like `plusDays()` return a new object. Use `Instant` for timestamps in databases and APIs. Use `ZonedDateTime` for user-facing times with timezone.

---

## Collections and Map Improvements

### Map API Enhancements

**Introduced:** Java 8 | **Status:** Final

- **What:** New default methods on `Map` for conditional operations.

```java
Map<String, Integer> scores = new HashMap<>();

// getOrDefault: return value or fallback without mutation
int score = scores.getOrDefault("Alice", 0);

// putIfAbsent: only puts if key is absent
scores.putIfAbsent("Alice", 100);

// computeIfAbsent: compute and store if absent (great for multi-maps)
Map<String, List<String>> groups = new HashMap<>();
groups.computeIfAbsent("fruits", k -> new ArrayList<>()).add("apple");

// compute: always recomputes
scores.compute("Alice", (k, v) -> v == null ? 1 : v + 1);

// merge: combine existing and new value
scores.merge("Alice", 10, Integer::sum);  // adds 10 to existing or sets to 10

// forEach
scores.forEach((k, v) -> System.out.println(k + "=" + v));

// replaceAll
scores.replaceAll((k, v) -> v * 2);
```

**Revision point:** `computeIfAbsent` is the idiomatic way to build multi-value maps without null checks. `merge` is cleaner than `compute` when you just want to combine old and new values.

---

### HashMap Internal Change

**Introduced:** Java 8 | **Status:** Final

- **What:** HashMap buckets switch from a linked list to a balanced red-black tree when a bucket has ≥ 8 entries.
- **Why:** Protects against hash collision DoS attacks and reduces worst-case lookup from O(n) to O(log n).

**Revision point:** Treeification threshold is 8 entries; it reverts to a list when entries drop to 6. The tree is ordered by hash code, then by identity if no `Comparable` ordering exists.

---

### Comparator Enhancements

**Introduced:** Java 8 | **Status:** Final

- **What:** New static and default methods on `Comparator` for composing complex comparators.

```java
List<Employee> employees = /* ... */;

// Sort by department, then salary descending, then name
employees.sort(
    Comparator.comparing(Employee::department)
              .thenComparingDouble(Employee::salary).reversed()
              .thenComparing(Employee::name)
);

// Null-safe comparator
Comparator<String> nullSafe = Comparator.nullsFirst(Comparator.naturalOrder());
```

**Revision point:** `comparing()` takes a key extractor and returns a `Comparator`. Chain `thenComparing()` for secondary sort. `reversed()` reverses the entire chain built so far.

---

### forEach in Iterable

**Introduced:** Java 8 | **Status:** Final

```java
List<String> list = List.of("a", "b", "c");
list.forEach(System.out::println);

Map<String, Integer> map = Map.of("a", 1, "b", 2);
map.forEach((k, v) -> System.out.println(k + "=" + v));
```

---

## Concurrency

### CompletableFuture

**Introduced:** Java 8 | **Status:** Final

- **What:** An enhanced `Future` that supports chaining, combining, and exception handling for async computation.
- **Why:** `Future.get()` blocks; `CompletableFuture` enables non-blocking async pipelines.

```java
// Async fetch and transform
CompletableFuture<User> future = CompletableFuture
        .supplyAsync(() -> userService.findById(1L))          // async task
        .thenApply(user -> enrichWithProfile(user))            // transform result
        .thenApply(user -> buildDto(user))                     // transform again
        .exceptionally(ex -> UserDto.empty());                 // handle error

// Combine two independent futures
CompletableFuture<UserDto> userFuture    = CompletableFuture.supplyAsync(() -> fetchUser(id));
CompletableFuture<OrderDto> orderFuture = CompletableFuture.supplyAsync(() -> fetchOrders(id));

CompletableFuture<DashboardDto> dashboard = userFuture
        .thenCombine(orderFuture, DashboardDto::new);

// Wait for all
CompletableFuture.allOf(userFuture, orderFuture).join();

// Get result (blocks)
UserDto dto = future.get(5, TimeUnit.SECONDS);
```

**Revision point:** `thenApply` transforms; `thenAccept` consumes; `thenRun` runs a `Runnable`. Methods with `Async` suffix (`thenApplyAsync`) run the callback on a different thread from `ForkJoinPool.commonPool()`.

---

### StampedLock

**Introduced:** Java 8 | **Status:** Final

- **What:** A lock with three modes: writing, reading, and optimistic reading.
- **Why:** Better throughput than `ReadWriteLock` for read-heavy workloads via optimistic reads (no actual lock acquisition).

```java
StampedLock lock = new StampedLock();

// Optimistic read (no lock — validate after)
long stamp = lock.tryOptimisticRead();
double x = point.x;
double y = point.y;
if (!lock.validate(stamp)) {
    // Data changed during read — fall back to read lock
    stamp = lock.readLock();
    try { x = point.x; y = point.y; }
    finally { lock.unlockRead(stamp); }
}
```

**Revision point:** `StampedLock` is not reentrant. Always use the returned stamp when releasing — losing a stamp causes a deadlock.

---

## NIO.2 Enhancements

### Files API Enhancements

**Introduced:** Java 8 | **Status:** Final

```java
// Lazy stream of lines (not loaded all at once)
try (Stream<String> lines = Files.lines(Path.of("data.csv"))) {
    lines.filter(l -> l.startsWith("2024"))
         .forEach(System.out::println);
}

// Walk directory tree lazily
try (Stream<Path> paths = Files.walk(Path.of("/data"))) {
    List<Path> javaFiles = paths
            .filter(p -> p.toString().endsWith(".java"))
            .collect(Collectors.toList());
}

// List immediate children
try (Stream<Path> entries = Files.list(Path.of("/tmp"))) {
    entries.forEach(System.out::println);
}
```

**Revision point:** `Files.lines()` and `Files.walk()` return lazy streams that hold an open file handle — always use try-with-resources.

---

## Base64

### Base64 API

**Introduced:** Java 8 | **Status:** Final

- **What:** `java.util.Base64` for encoding and decoding Base64. Three variants: basic, URL-safe, MIME.
- **Why:** Replaces the internal `sun.misc.BASE64Encoder` (never part of the public API).

```java
String encoded = Base64.getEncoder().encodeToString("hello:world".getBytes());
byte[] decoded = Base64.getDecoder().decode(encoded);

// URL-safe (uses - and _ instead of + and /)
String urlSafe = Base64.getUrlEncoder().encodeToString(data);
```

---

## StringJoiner

### StringJoiner

**Introduced:** Java 8 | **Status:** Final

- **What:** Builds a string with a delimiter and optional prefix/suffix.
- **Why:** Useful when joining values in a loop without streams.

```java
StringJoiner joiner = new StringJoiner(", ", "[", "]");
joiner.add("Alice").add("Bob").add("Charlie");
System.out.println(joiner); // [Alice, Bob, Charlie]

// Equivalent with streams
String result = Stream.of("Alice", "Bob").collect(Collectors.joining(", ", "[", "]"));
```

---

## JVM and GC

### PermGen Removed → Metaspace

**Introduced:** Java 8 | **Status:** Final

- **What:** PermGen (Permanent Generation) was removed. Class metadata now lives in native memory called Metaspace.
- **Why:** PermGen had a fixed size and caused `OutOfMemoryError: PermGen space`. Metaspace grows dynamically from native memory.
- **Example:** No code change needed. Remove `-XX:PermSize` and `-XX:MaxPermSize` flags. Use `-XX:MaxMetaspaceSize=256m` to cap Metaspace.

**Revision point:** Metaspace is unbounded by default. Always set `-XX:MaxMetaspaceSize` in production to prevent native memory exhaustion.

---

### Arrays.parallelSort()

**Introduced:** Java 8 | **Status:** Final

- **What:** Sorts arrays using parallel merge sort on the `ForkJoinPool.commonPool()`.
- **Why:** Faster than `Arrays.sort()` for large arrays on multi-core systems.

```java
int[] bigArray = new int[1_000_000];
// fill...
Arrays.parallelSort(bigArray);
```

**Revision point:** Only faster for large arrays (typically >8,192 elements). Falls back to sequential sort for small arrays.

---

## Deprecated / Removed

| Item | Status | Notes |
|------|--------|-------|
| `java.util.Date` / `Calendar` | Soft deprecated | Replaced by `java.time` API |
| Nashorn JS Engine | Added in Java 8 | Later removed in Java 15 |

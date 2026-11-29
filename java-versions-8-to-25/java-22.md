# Java 22 — March 2024

Foreign Function & Memory API finalized. Unnamed Variables finalized. Stream Gatherers and launch of multi-file programs added.

---

## Foreign Function & Memory API — Final

### FFM API (Final)

**Introduced:** Java 14 (incubator) | **Status:** Final in Java 22 (JEP 454)

- **What:** A pure-Java API to call native (C/C++) libraries and access off-heap memory without JNI.
- **Why:** JNI is dangerous, verbose, and hard to maintain. FFM provides safe, memory-managed native interop.

```java
// Call a native C function (e.g., strlen from libc)
try (Arena arena = Arena.ofConfined()) {

    // Load native library
    Linker linker = Linker.nativeLinker();
    SymbolLookup stdlib = linker.defaultLookup();

    // Find the function
    MethodHandle strlen = linker.downcallHandle(
            stdlib.find("strlen").orElseThrow(),
            FunctionDescriptor.of(ValueLayout.JAVA_LONG, ValueLayout.ADDRESS)
    );

    // Allocate native memory and write a string
    MemorySegment str = arena.allocateFrom("Hello, native world!");

    // Call the native function
    long length = (long) strlen.invoke(str);
    System.out.println("Length: " + length);  // 20
}

// Allocate and read off-heap memory
try (Arena arena = Arena.ofConfined()) {
    MemorySegment segment = arena.allocate(1024);  // 1KB off-heap
    segment.set(ValueLayout.JAVA_INT, 0, 42);      // write int at offset 0
    int value = segment.get(ValueLayout.JAVA_INT, 0);  // read back
}
```

**Revision point:** `Arena` manages memory lifecycle — when the arena closes, the memory is freed. Use `Arena.ofConfined()` for single-thread access, `Arena.ofShared()` for multi-thread access.

---

## Language — Final

### Unnamed Variables and Patterns (Final)

**Introduced:** Java 21 (preview) | **Status:** Final in Java 22 (JEP 456)

- **What:** Use `_` for variables or patterns you deliberately ignore.

```java
// Catch without using the exception variable
try {
    parseJson(input);
} catch (JsonParseException _) {
    return Response.badRequest();
}

// Loop counting without using the element
int count = 0;
for (var _ : collection) count++;

// Lambda ignoring a parameter
BiFunction<String, Integer, String> fn = (s, _) -> s.toUpperCase();

// Switch pattern — match type but don't bind
String result = switch (obj) {
    case Integer i -> "int: " + i;
    case String _  -> "some string";
    default        -> "other";
};

// Unnamed pattern in record deconstruction
if (point instanceof Point(int x, _)) {
    System.out.println("x = " + x);  // only care about x
}
```

---

## Streams

### Stream Gatherers (Preview)

**Introduced:** Java 22 | **Status:** Preview (JEP 461) → Final in Java 24 (JEP 485)

- **What:** `Stream.gather(Gatherer)` is a generalized intermediate operation. `Gatherer` can be stateful, can produce output for every input, and can short-circuit.
- **Why:** Stream API's intermediate operations (`filter`, `map`, `flatMap`) are fixed. `Gatherer` allows user-defined, composable intermediate operations — including sliding windows, batching, and state-based transforms.

```java
// Built-in gatherers in java.util.stream.Gatherers
import java.util.stream.Gatherers;

List<Integer> numbers = List.of(1, 2, 3, 4, 5, 6, 7, 8);

// Sliding window of size 3
numbers.stream()
       .gather(Gatherers.windowSliding(3))
       .forEach(System.out::println);
// [1, 2, 3]
// [2, 3, 4]
// [3, 4, 5]
// [4, 5, 6]
// [5, 6, 7]
// [6, 7, 8]

// Fixed window (non-overlapping batches)
numbers.stream()
       .gather(Gatherers.windowFixed(3))
       .forEach(System.out::println);
// [1, 2, 3]
// [4, 5, 6]
// [7, 8]

// Scan (running total)
numbers.stream()
       .gather(Gatherers.scan(() -> 0, Integer::sum))
       .forEach(System.out::println);
// 1, 3, 6, 10, 15, 21, 28, 36

// mapConcurrent — apply a mapper concurrently with limited parallelism
List<String> results = urls.stream()
        .gather(Gatherers.mapConcurrent(8, this::fetchUrl))
        .toList();

// Custom Gatherer — fold until a condition
// (stateful, produces batches)
```

**Revision point:** `Gatherers.windowSliding(n)` and `windowFixed(n)` are the most practically useful. `mapConcurrent` is a clean replacement for parallel stream + flat-map patterns.

---

## Running Java

### Launch Multi-File Source-Code Programs

**Introduced:** Java 22 | **Status:** Final (JEP 458)

- **What:** `java Main.java` can now launch a program that spans multiple `.java` source files in the same directory (without compiling first).
- **Why:** Extends the Java 11 single-file launch to multi-file scripts.

```bash
# Directory: src/
# Main.java, User.java, OrderService.java

java Main.java  # all Java files in the directory are compiled and Main is run
```

---

## Language — Preview

### Statements before super() (Preview)

**Introduced:** Java 22 | **Status:** Preview (JEP 447) — previously called "Flexible Constructor Bodies"

- **What:** A constructor can have statements before `super()` or `this()`, as long as they do not access `this`.
- **Why:** Currently, all code must come after `super()`. This restriction makes validation and argument preparation awkward.

```java
class PositiveNumber extends Number {
    PositiveNumber(int n) {
        // Java 22 preview: validation BEFORE super()
        if (n <= 0) throw new IllegalArgumentException("Must be positive: " + n);
        super(n);  // super() can now follow validation statements
    }
}

// No longer need to extract logic to static helper methods
class Employee extends Person {
    Employee(String firstName, String lastName) {
        // Currently requires: super(firstName + " " + lastName)
        // With this feature:
        var fullName = firstName.strip() + " " + lastName.strip();
        super(fullName);
    }
}
```

---

## Concurrency

### Structured Concurrency (Preview 2)

**Introduced:** Java 21 (preview) | **Status:** Preview 2 in Java 22 (JEP 462) → Final in Java 24

Minor API refinements. See Java 24 for final.

---

### Scoped Values (Preview 2)

**Introduced:** Java 21 (preview) | **Status:** Preview 2 in Java 22 (JEP 464) → Final in Java 24

Minor API refinements. See Java 24 for final.

---

## GC

### Region Pinning for G1

**Introduced:** Java 22 | **Status:** Final (JEP 423)

- **What:** G1 can now pin individual heap regions during JNI critical sections, instead of pausing GC entirely.
- **Why:** Previously, JNI critical sections (`GetPrimitiveArrayCritical`) blocked G1 GC for the entire duration. With pinning, only the pinned region is excluded.

**Revision point:** This reduces GC latency for applications making heavy use of JNI (e.g., numerical libraries, TensorFlow Java).

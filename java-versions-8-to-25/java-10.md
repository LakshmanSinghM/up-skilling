# Java 10 — March 2018

A short feature release. The headline feature is `var`. Several GC and JVM improvements under the hood.

---

## Language Features

### Local Variable Type Inference (var)

**Introduced:** Java 10 | **Status:** Final

- **What:** `var` lets the compiler infer the type of a local variable from its initializer. No `var` in fields, method parameters, or return types.
- **Why:** Reduces verbosity for local variables with long or obvious types.

```java
// Without var
Map<String, List<OrderDto>> ordersByCustomer = new HashMap<String, List<OrderDto>>();
BufferedReader reader = new BufferedReader(new InputStreamReader(System.in));

// With var — compiler infers the type from the right-hand side
var ordersByCustomer = new HashMap<String, List<OrderDto>>();
var reader = new BufferedReader(new InputStreamReader(System.in));

// Useful in for-each
for (var entry : map.entrySet()) {
    System.out.println(entry.getKey() + ": " + entry.getValue());
}

// Works with try-with-resources
try (var connection = dataSource.getConnection()) {
    // ...
}
```

**Revision point:** `var` is not a keyword — it is a reserved type name. It only works for local variables with an initializer. The inferred type is still static — `var` does not make Java dynamically typed. `var x = null;` does not compile (cannot infer type from null).

---

### var — What You CANNOT Do

```java
// NO: method parameter
void process(var input) { }  // compile error

// NO: return type
var process() { return "value"; }  // compile error

// NO: field
class MyClass {
    var field = "hello";  // compile error
}

// NO: no initializer
var x;  // compile error

// NO: initializer is null
var x = null;  // compile error (ambiguous type)

// YES: works in lambda parameters (Java 11+)
// See Java 11 notes
```

---

## Collections

### List.copyOf(), Set.copyOf(), Map.copyOf()

**Introduced:** Java 10 | **Status:** Final

- **What:** Returns an unmodifiable copy of the given collection.
- **Why:** Defensive copy that is also immutable — unlike `Collections.unmodifiableList()` which is a view.

```java
List<String> mutable = new ArrayList<>(List.of("a", "b", "c"));
List<String> immutable = List.copyOf(mutable);

mutable.add("d");
System.out.println(immutable);  // [a, b, c] — not affected by mutation

immutable.add("x");  // throws UnsupportedOperationException
```

**Revision point:** `List.copyOf()` creates a snapshot — not a live view. `null` elements are not allowed.

---

### Collectors.toUnmodifiableList/Set/Map

**Introduced:** Java 10 | **Status:** Final

- **What:** Stream collectors that produce unmodifiable collections directly.

```java
List<String> result = stream.collect(Collectors.toUnmodifiableList());
Set<String>  result = stream.collect(Collectors.toUnmodifiableSet());
Map<K, V>    result = stream.collect(Collectors.toUnmodifiableMap(
    Entry::getKey, Entry::getValue
));
```

---

### Optional.orElseThrow()

**Introduced:** Java 10 | **Status:** Final

- **What:** A no-argument version of `orElseThrow()` that throws `NoSuchElementException`.
- **Why:** More semantically clear than `get()` (which also throws, but less obviously).

```java
User user = findUser(id).orElseThrow();  // throws NoSuchElementException if empty
// Equivalent to get() but more readable in intent
```

**Revision point:** Prefer `orElseThrow(() -> new UserNotFoundException(id))` in service code — the descriptive exception is more useful. `orElseThrow()` with no args is for internal/test code where the absence is truly unexpected.

---

## JVM and GC

### Parallel Full GC for G1

**Introduced:** Java 10 | **Status:** Final

- **What:** G1's full GC (last-resort collection) now runs in parallel using multiple threads.
- **Why:** Java 9's G1 had a single-threaded full GC — a significant pause when it triggered.
- **Example:** No code change. Full GC pauses reduced significantly on multi-core systems.

**Revision point:** A G1 full GC should still be treated as a signal of memory pressure. It is a last resort, not a normal event.

---

### Application Class-Data Sharing (AppCDS)

**Introduced:** Java 10 | **Status:** Final (Class-Data Sharing existed since Java 5; AppCDS was Java 10)

- **What:** Extends Class-Data Sharing to allow application classes (not just JDK classes) to be archived and shared.
- **Why:** Reduces startup time and memory footprint by sharing class metadata across JVM instances.

```bash
# Step 1: Create a list of classes to archive
java -Xshare:off -XX:DumpLoadedClassList=classes.lst -cp app.jar com.example.Main

# Step 2: Create the shared archive
java -Xshare:dump -XX:SharedClassListFile=classes.lst \
     -XX:SharedArchiveFile=app-cds.jsa -cp app.jar

# Step 3: Run with the archive
java -Xshare:on -XX:SharedArchiveFile=app-cds.jsa -cp app.jar com.example.Main
```

**Revision point:** AppCDS significantly reduces startup time for Spring Boot apps. Java 13 added Dynamic CDS, which eliminates steps 1 and 2.

---

### Thread-Local Handshakes

**Introduced:** Java 10 | **Status:** Final

- **What:** JVM can stop individual threads (not all threads) for operations like stack trace collection.
- **Why:** Reduces safepoint stop-the-world pauses for operations that only need one thread stopped.
- **Example:** No code change — JVM-internal improvement. `jstack` and profilers benefit directly.

---

### Heap Allocation on Alternative Memory Devices

**Introduced:** Java 10 | **Status:** Final

- **What:** JVM heap can be allocated on non-DRAM memory (e.g., NV-DIMMs, persistent memory).
- **Why:** Enables large heap sizes on cheaper persistent memory hardware.

```bash
java -XX:AllocateHeapAt=/mnt/nvdimm MyApp
```

---

## Developer Tools

### Time-Based Release Versioning

**Introduced:** Java 10 | **Status:** Final

- **What:** Java adopted a new version string format: `$FEATURE.$INTERIM.$UPDATE.$PATCH`.
- **Why:** The old version numbering (`1.8`, `1.9`) was confusing. New format: `10`, `11`, `17`, `21`.

```java
System.out.println(System.getProperty("java.version")); // "10.0.2"
Runtime.Version v = Runtime.version();
v.feature();  // 10
v.update();   // 2
```

---

## Removed

| Item | Removed | Notes |
|------|---------|-------|
| `javah` tool | Java 10 | Functionality merged into `javac` with `-h` flag |
| `java.se.ee` module | Java 11 (announced in 10) | Java EE / CORBA APIs |

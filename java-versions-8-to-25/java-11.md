# Java 11 — September 2018 (LTS)

The first LTS after Java 8. The go-to migration target for Java 8 shops. HTTP Client finalized, String utility methods added, single-file program launch.

---

## Language Features

### Local Variable Syntax for Lambda Parameters (var in lambdas)

**Introduced:** Java 11 | **Status:** Final

- **What:** `var` can be used as a type in lambda parameter lists.
- **Why:** Allows annotations on lambda parameters, since you cannot annotate inferred-type parameters without declaring a type.

```java
// Before Java 11: cannot annotate inferred lambda parameters
// (String s) -> s.toUpperCase()   works, but verbose

// Java 11: var enables annotation on lambda parameters
Consumer<String> c = (@NonNull var s) -> System.out.println(s.toUpperCase());

// All parameters must be var or none
BiFunction<String, String, String> concat = (var a, var b) -> a + b;
```

**Revision point:** `var` in lambda parameters is primarily useful for adding annotations. If you don't need annotations, inferred types (no declaration) are still more concise.

---

## String Methods

### New String Methods

**Introduced:** Java 11 | **Status:** Final

- **What:** Utility methods for common string operations — `isBlank()`, `lines()`, `strip()`, `repeat()`.

```java
// isBlank() — true for empty string or whitespace-only (Unicode-aware)
"".isBlank();          // true
"  \t\n".isBlank();   // true
" hello ".isBlank();   // false

// strip() — Unicode-aware whitespace trimming (vs trim() which only handles ASCII whitespace)
"  hello  ".strip();         // "hello"
"  hello  ".stripLeading();  // "hello  "
"  hello  ".stripTrailing(); // "  hello"

// lines() — splits on line terminators, returns a lazy Stream<String>
"line1\nline2\nline3".lines().count();     // 3
"line1\nline2".lines().collect(Collectors.toList()); // [line1, line2]

// repeat() — repeats the string n times
"ab".repeat(3);  // "ababab"
"-".repeat(50);  // "----...----" (50 dashes)
```

**Revision point:** `strip()` uses Unicode definition of whitespace; `trim()` only strips characters ≤ U+0020. Always use `strip()` in new code.

---

## File I/O

### Files.readString() and Files.writeString()

**Introduced:** Java 11 | **Status:** Final

- **What:** Read/write an entire file as a `String` in one call.
- **Why:** Previously required `new String(Files.readAllBytes(path))` — verbose.

```java
// Read entire file as String
String content = Files.readString(Path.of("config.json"));
String utf16   = Files.readString(Path.of("data.txt"), StandardCharsets.UTF_16);

// Write String to file
Files.writeString(Path.of("output.txt"), "Hello World");
Files.writeString(Path.of("output.txt"), "Appended", StandardOpenOption.APPEND);
```

---

### Path.of()

**Introduced:** Java 11 | **Status:** Final

- **What:** Factory method `Path.of(String)` as a cleaner alternative to `Paths.get(String)`.

```java
Path path = Path.of("/data/files/report.csv");
Path combined = Path.of("/data", "files", "report.csv");

// Equivalent (Paths.get still works, Path.of is preferred)
Path old = Paths.get("/data/files/report.csv");
```

---

## HTTP Client

### HTTP Client API (Standard)

**Introduced:** Java 11 | **Status:** Final (was Incubator in Java 9)

- **What:** A modern HTTP client supporting HTTP/1.1, HTTP/2, WebSocket, synchronous and asynchronous modes.
- **Why:** `HttpURLConnection` is verbose and has no async or HTTP/2 support.

```java
HttpClient client = HttpClient.newBuilder()
        .connectTimeout(Duration.ofSeconds(10))
        .followRedirects(HttpClient.Redirect.NORMAL)
        .build();

// Synchronous GET
HttpRequest request = HttpRequest.newBuilder()
        .uri(URI.create("https://api.example.com/users/1"))
        .header("Accept", "application/json")
        .timeout(Duration.ofSeconds(5))
        .GET()
        .build();

HttpResponse<String> response = client.send(request, HttpResponse.BodyHandlers.ofString());
System.out.println(response.statusCode());  // 200
System.out.println(response.body());        // JSON string

// Asynchronous GET — returns CompletableFuture
CompletableFuture<HttpResponse<String>> future = client.sendAsync(
        request, HttpResponse.BodyHandlers.ofString());

future.thenApply(HttpResponse::body)
      .thenAccept(System.out::println);

// POST with JSON body
HttpRequest postRequest = HttpRequest.newBuilder()
        .uri(URI.create("https://api.example.com/users"))
        .header("Content-Type", "application/json")
        .POST(HttpRequest.BodyPublishers.ofString("{\"name\":\"Alice\"}"))
        .build();
```

**Revision point:** `HttpClient` is thread-safe and should be reused across requests (similar to `OkHttpClient`). Create once, reuse everywhere. It supports HTTP/2 multiplexing automatically when the server supports it.

---

## Functional

### Predicate.not()

**Introduced:** Java 11 | **Status:** Final

- **What:** A static method that negates a predicate. `Predicate.not(pred)` is equivalent to `pred.negate()`.
- **Why:** More readable when using method references — `Predicate.not(String::isBlank)` reads naturally.

```java
// Without Predicate.not
List<String> nonEmpty = lines.stream()
        .filter(s -> !s.isBlank())
        .collect(Collectors.toList());

// With Predicate.not — cleaner with method reference
List<String> nonEmpty = lines.stream()
        .filter(Predicate.not(String::isBlank))
        .collect(Collectors.toList());
```

---

### Optional.isEmpty()

**Introduced:** Java 11 | **Status:** Final

- **What:** Returns `true` if the Optional is empty. The complement of `isPresent()`.
- **Why:** Avoids `!optional.isPresent()` double negation.

```java
Optional<User> user = findUser(id);
if (user.isEmpty()) {
    throw new UserNotFoundException(id);
}
```

---

## Collection

### Collection.toArray(IntFunction)

**Introduced:** Java 11 | **Status:** Final

- **What:** `collection.toArray(String[]::new)` — cleaner array conversion using a constructor reference.

```java
List<String> list = List.of("a", "b", "c");
String[] array = list.toArray(String[]::new);  // cleaner than list.toArray(new String[0])
```

---

## Running Java Programs

### Launch Single-File Source-Code Programs

**Introduced:** Java 11 | **Status:** Final

- **What:** Run a single `.java` file directly without compiling first.
- **Why:** Removes friction for scripts, quick utilities, and learning.

```bash
# No javac needed
java HelloWorld.java

# With arguments
java HelloWorld.java Alice Bob

# Script-like: add shebang on Unix
#!/path/to/java --source 17
// rest of Java code
```

**Revision point:** This only works for single-file programs. The file is compiled in-memory and immediately executed. The class name does not need to match the filename.

---

## JVM and GC

### ZGC (Experimental)

**Introduced:** Java 11 | **Status:** Experimental → Production-ready in Java 15

- **What:** A scalable, low-latency GC with sub-millisecond pause times, designed for heaps from MB to TB.
- **Why:** G1 pauses can reach hundreds of milliseconds on large heaps. ZGC keeps pauses under 1ms regardless of heap size.

```bash
java -XX:+UseZGC -Xmx4g MyApp  # experimental in Java 11
```

---

### Epsilon GC (No-Op)

**Introduced:** Java 11 | **Status:** Final (Experimental for production use)

- **What:** A GC that handles allocation but never reclaims memory.
- **Why:** Performance testing (isolate allocation cost), short-lived programs, and extremely latency-sensitive contexts where GC pauses are unacceptable.

```bash
java -XX:+UnlockExperimentalVMOptions -XX:+UseEpsilonGC MyApp
# App will die with OOM when heap is exhausted
```

---

### Nest-Based Access Control

**Introduced:** Java 11 | **Status:** Final

- **What:** Inner classes and their enclosing classes are "nestmates" — they can access each other's private members without synthetic bridge methods.
- **Why:** Removes artificial bridge methods that existed pre-Java 11, improving security and reducing bytecode complexity.
- **Example:** No code change. The JVM and compiler handle this transparently.

---

### Flight Recorder Open-Sourced

**Introduced:** Java 11 | **Status:** Final (was commercial in Java 8/9/10)

- **What:** Java Flight Recorder (JFR) is a low-overhead event recording framework for profiling and diagnostics.
- **Why:** Previously required Oracle commercial license. Now free in OpenJDK 11+.

```bash
# Record for 60 seconds
java -XX:StartFlightRecording=duration=60s,filename=recording.jfr MyApp

# Or programmatically
Recording recording = new Recording();
recording.enable("jdk.GCHeapSummary").withPeriod(Duration.ofSeconds(5));
recording.start();
```

---

## Cryptography

### ChaCha20-Poly1305 Cipher

**Introduced:** Java 11 | **Status:** Final

- **What:** ChaCha20 and ChaCha20-Poly1305 stream cipher implementations added to the JCA.
- **Why:** Modern cipher used in TLS 1.3; faster than AES on CPUs without AES hardware acceleration.

```java
Cipher cipher = Cipher.getInstance("ChaCha20-Poly1305");
```

---

## Removed

| Item | Notes |
|------|-------|
| Java EE modules (`java.xml.ws`, `java.xml.bind`, `java.activation`, etc.) | Removed per JEP 320. Use Jakarta EE dependencies (e.g., `jakarta.xml.bind-api`) |
| CORBA modules | Removed — was `java.corba` |
| `javaws` (Web Start) | Removed |
| `appletviewer` tool | Removed |

> **Impact:** Spring Boot 3.x requires Java 17+. Spring Boot 2.x (which many teams use on Java 11) needs to add Jakarta EE dependencies explicitly for JAXB, etc.

---

## Deprecated

| Item | Notes |
|------|-------|
| Nashorn JavaScript Engine | Deprecated for removal (removed in Java 15) |
| `ThreadPoolExecutor.finalize()` | Deprecated; never rely on finalizers for cleanup |

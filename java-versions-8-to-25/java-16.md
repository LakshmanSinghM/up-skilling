# Java 16 — March 2021

Records and Pattern Matching for `instanceof` finalized. `Stream.toList()` added. First incubator of the Foreign Memory and Vector APIs.

---

## Language Features — Final

### Records (Final)

**Introduced:** Java 14 (preview) | **Status:** Final in Java 16 (JEP 395)

- **What:** Transparent, immutable data carriers with auto-generated constructor, accessors, `equals`, `hashCode`, `toString`.

```java
// Canonical record
record UserDto(Long id, String name, String email, String role) {}

// Record as a method return type (replaces Pair/Tuple hacks)
record PageResult<T>(List<T> content, long total, int page, int size) {
    int totalPages() {
        return (int) Math.ceil((double) total / size);
    }
}

// In Spring MVC — clean response body
@GetMapping("/users")
public ResponseEntity<PageResult<UserDto>> listUsers(Pageable pageable) {
    Page<User> page = userRepository.findAll(pageable);
    List<UserDto> dtos = page.getContent().stream()
            .map(u -> new UserDto(u.getId(), u.getName(), u.getEmail(), u.getRole()))
            .toList();  // Java 16
    return ResponseEntity.ok(new PageResult<>(dtos, page.getTotalElements(),
            pageable.getPageNumber(), pageable.getPageSize()));
}

// Validation in compact constructor
record Temperature(double celsius) {
    Temperature {
        if (celsius < -273.15) throw new IllegalArgumentException("Below absolute zero");
    }
    double fahrenheit() { return celsius * 9.0 / 5.0 + 32; }
}
```

**Revision point:** Records are `final`. No instance fields beyond those in the header. Accessors are `name()`, not `getName()`. Jackson serializes records correctly from Jackson 2.12+. JPA entities cannot be records (entities need a no-arg constructor and mutable fields).

---

### Pattern Matching for instanceof (Final)

**Introduced:** Java 14 (preview) | **Status:** Final in Java 16 (JEP 394)

```java
// Clean type checking without casting
Object value = getValue();

if (value instanceof Integer i) {
    System.out.println("Integer: " + (i * 2));
} else if (value instanceof String s && !s.isEmpty()) {
    System.out.println("Non-empty String: " + s.toUpperCase());
} else if (value instanceof List<?> list) {
    System.out.println("List with " + list.size() + " elements");
}

// Null-safe: null never matches instanceof
Object obj = null;
if (obj instanceof String s) {  // false — no NPE
    // never reached
}
```

---

## Stream Enhancements

### Stream.toList()

**Introduced:** Java 16 | **Status:** Final

- **What:** `Stream.toList()` returns an unmodifiable `List` directly, without a `Collectors.toList()` call.
- **Why:** `Collectors.toList()` is verbose and returns a mutable `ArrayList`. `toList()` is concise and returns an unmodifiable list.

```java
// Before Java 16
List<String> names = users.stream()
        .map(User::getName)
        .collect(Collectors.toList());  // mutable ArrayList

// Java 16+
List<String> names = users.stream()
        .map(User::getName)
        .toList();  // unmodifiable — cannot add/remove

// If you need a mutable list
List<String> mutable = users.stream()
        .map(User::getName)
        .collect(Collectors.toList());
```

**Revision point:** `Stream.toList()` returns an unmodifiable list; `Collectors.toList()` returns a mutable `ArrayList`. `Collectors.toUnmodifiableList()` also returns an unmodifiable list but is more verbose. Use `toList()` by default in Java 16+.

---

## Language — Preview

### Sealed Classes — Preview 2

**Introduced:** Java 15 (preview) | **Status:** Preview 2 in Java 16 — final in Java 17

Minor refinements to sealed class rules (see Java 15 and Java 17 for full detail).

---

## Foreign APIs (Incubator)

### Foreign Linker API (Incubator)

**Introduced:** Java 16 | **Status:** Incubator (JEP 389) → Final as FFM API in Java 22

- **What:** An API to call native (C) code from Java without JNI.
- **Why:** JNI is complex and error-prone. The Foreign Linker API provides a pure-Java way to call native libraries.

> See Java 22 for the final Foreign Function & Memory (FFM) API.

---

### Foreign-Memory Access API (Incubator)

**Introduced:** Java 14 (incubator) | **Status:** Incubator 3rd round in Java 16 (JEP 393) → Final in Java 22

- **What:** An API to safely access off-heap memory.
- **Why:** Replaces `sun.misc.Unsafe` for off-heap operations with a safe, structured API.

> See Java 22 for the final FFM API.

---

### Vector API (Incubator)

**Introduced:** Java 16 | **Status:** Incubator (JEP 338) — still incubating through Java 24

- **What:** An API to express vector computations that reliably compile to SIMD CPU instructions.
- **Why:** Enables automatic vectorization for numeric processing workloads.

```java
// Using SIMD vectorized addition (conceptual — incubator API)
VectorSpecies<Float> SPECIES = FloatVector.SPECIES_256;
float[] a = new float[1024];
float[] b = new float[1024];
float[] c = new float[1024];

for (int i = 0; i < a.length; i += SPECIES.length()) {
    var va = FloatVector.fromArray(SPECIES, a, i);
    var vb = FloatVector.fromArray(SPECIES, b, i);
    va.add(vb).intoArray(c, i);
}
```

---

## Networking

### Unix-Domain Socket Channels

**Introduced:** Java 16 | **Status:** Final (JEP 380)

- **What:** `SocketChannel` and `ServerSocketChannel` now support Unix-domain sockets.
- **Why:** Unix-domain sockets are faster than TCP loopback for inter-process communication on the same host.

```java
Path socketFile = Path.of("/tmp/my-service.sock");

// Server
try (ServerSocketChannel server = ServerSocketChannel.open(StandardProtocolFamily.UNIX)) {
    server.bind(UnixDomainSocketAddress.of(socketFile));
    SocketChannel client = server.accept();
}

// Client
try (SocketChannel channel = SocketChannel.open(StandardProtocolFamily.UNIX)) {
    channel.connect(UnixDomainSocketAddress.of(socketFile));
}
```

---

## JVM

### Strongly Encapsulate JDK Internals

**Introduced:** Java 16 | **Status:** Final (JEP 396)

- **What:** JDK internal APIs (non-public) are now strongly encapsulated by default. Access via `--add-opens` requires explicit opt-in.
- **Why:** Prevents accidental dependency on private APIs. Required for long-term JDK evolution.

```bash
# Allow Hibernate/Spring to access internal APIs
--add-opens java.base/java.lang=ALL-UNNAMED
--add-opens java.base/java.util=ALL-UNNAMED
```

**Revision point:** This is why old Spring Boot (pre-2.5), Hibernate (pre-5.4.4), and Lombok versions break on Java 16. Update your dependencies before migrating.

---

### Packaging Tool (Final)

**Introduced:** Java 14 (incubator) | **Status:** Final in Java 16 (JEP 392)

- **What:** `jpackage` tool creates native installers (`.msi`, `.pkg`, `.deb`, `.rpm`) for Java applications.

```bash
jpackage --input target/ \
         --name MyApp \
         --main-jar myapp.jar \
         --main-class com.example.Main \
         --type msi
```

---

## Deprecated

| Item | Notes |
|------|-------|
| `java.lang.Object.finalize()` | Formally deprecated for removal (JEP 421 in Java 18); `Cleaner` is the replacement |
| Primitive wrapper constructors (`new Integer(5)`) | Use `Integer.valueOf(5)` or autoboxing |

# Java 25 — September 2025 (LTS)

> **Note:** Java 25 is the upcoming LTS release (scheduled September 2025). Content below is based on JEPs in progress, early access builds, and official OpenJDK roadmap as of early 2025. Exact features may change before the final release.

---

## Overview

Java 25 is the next Long-Term Support release, following Java 21. It finalizes several features that have been in preview/incubator across Java 22, 23, and 24.

**LTS cadence:** Java 25 will be supported for years — it is the production target for teams currently on Java 17 or Java 21 planning their next migration.

---

## Expected Final Features

### Primitive Types in Patterns (Final)

**Introduced:** Java 23 (preview) | **Expected Status:** Final in Java 25

- **What:** Primitive types in `instanceof`, `switch`, and record patterns.

```java
// Fully integrated primitive patterns
Object score = 95;

if (score instanceof int i && i > 90) {
    System.out.println("Excellent: " + i);
}

// Switch on any type including primitives
switch (score) {
    case int i when i >= 90 -> "A";
    case int i when i >= 80 -> "B";
    case String s           -> "Letter grade: " + s;
    default                 -> "Unknown";
}
```

---

### Flexible Constructor Bodies (Final)

**Introduced:** Java 22 (preview) | **Expected Status:** Final in Java 25

- **What:** Statements before `super()` or `this()` in constructors, as long as they don't access `this`.

```java
class PositiveLong {
    final long value;

    PositiveLong(long value) {
        // Validation and preparation before super()
        if (value <= 0) throw new IllegalArgumentException("Must be positive");
        super();
        this.value = value;
    }
}

class SecureHash extends Hash {
    SecureHash(byte[] data) {
        // Preprocessing before super
        var normalized = normalize(data);
        super(normalized);
    }
    private static byte[] normalize(byte[] d) { ... }
}
```

---

### Module Import Declarations (Final)

**Introduced:** Java 23 (preview) | **Expected Status:** Final in Java 25

```java
// Single import for all types from a module
import module java.base;
import module java.net.http;

void main() {
    var client = HttpClient.newHttpClient();
    var request = HttpRequest.newBuilder()
            .uri(URI.create("https://api.example.com/data"))
            .build();
    var response = client.send(request, HttpResponse.BodyHandlers.ofString());
    System.out.println(response.body());
}
```

---

## Features in Preview / Incubator

### Value Classes (Project Valhalla — Preview expected)

**Status:** Long-running research project — may preview in Java 25

- **What:** Classes whose instances are compared by value (like primitives) instead of identity. No identity, no synchronization, potentially stack-allocated.
- **Why:** Avoids boxing overhead for numeric/value-type abstractions. `Complex`, `Point`, `Money` could be as efficient as `double`.

```java
// Speculative syntax — not yet finalized
value class Complex {
    double real;
    double imaginary;

    Complex add(Complex other) {
        return new Complex(real + other.real, imaginary + other.imaginary);
    }
}

// No heap allocation — stored inline in arrays and objects
Complex[] data = new Complex[1000];  // stored inline, not as reference array
```

> This is Project Valhalla's main goal. The JEP process is ongoing — may appear as a preview in Java 25 or a later release.

---

### Vector API (Expected to Finalize Eventually)

**Status:** Incubator since Java 16 — still incubating; may stabilize after Project Valhalla

- **What:** SIMD vectorized computations using the Java Vector API.
- **Why:** Waiting on Project Valhalla (value types) to provide the right foundation for the API.

> Do not use in production — API will change.

---

## JVM Improvements Expected

### Ahead-of-Time Compilation Improvements

Building on the AOT class loading from Java 24, Java 25 is expected to extend AOT coverage and improve startup performance further for Spring Boot and framework-heavy applications.

---

## Migration: Java 21 → Java 25

| Area | What to Check |
|------|--------------|
| Language | Primitive patterns, flexible constructors if using `--enable-preview` from prior versions |
| Security | Security Manager fully gone since Java 24 — fix any remaining usages |
| sun.misc.Unsafe | Memory-access methods removed in Java 24 — migrate to VarHandle or FFM API |
| ZGC | Non-generational mode gone — remove any `-XX:-ZGenerational` flags |
| Dependencies | Ensure Spring Boot 4.x / Hibernate 7.x compatibility (expected for Java 25 LTS cycle) |

---

## LTS Recommendation

| Current Version | Recommended Migration Path |
|----------------|---------------------------|
| Java 8 | → Java 21 (immediate), plan for Java 25 |
| Java 11 | → Java 21 (immediate), plan for Java 25 |
| Java 17 | → Java 21 now, Java 25 when released |
| Java 21 | → Java 25 when available (LTS to LTS) |

---

> **Revision point:** Java 25 is the LTS that will likely anchor the ecosystem for 2025–2030, just as Java 8 anchored 2014–2022 and Java 17/21 anchor the current transition period. Plan upgrades now.

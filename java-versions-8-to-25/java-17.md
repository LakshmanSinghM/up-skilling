# Java 17 — September 2021 (LTS)

The current recommended LTS. Sealed Classes finalized. Strong encapsulation of JDK internals enforced. The go-to migration target from Java 11.

---

## Language Features — Final

### Sealed Classes (Final)

**Introduced:** Java 15 (preview) | **Status:** Final in Java 17 (JEP 409)

- **What:** `sealed` classes and interfaces restrict which classes can extend/implement them. Permitted subtypes must be listed with `permits`.
- **Why:** Models closed type hierarchies. The compiler knows all subtypes — enables exhaustive pattern matching switch (Java 21).

```java
// Payment processing domain model
sealed interface Shape permits Circle, Rectangle, Triangle {}

record Circle(double radius) implements Shape {}
record Rectangle(double width, double height) implements Shape {}
final class Triangle implements Shape {
    final double base, height;
    Triangle(double base, double height) {
        this.base = base;
        this.height = height;
    }
}

// Exhaustive pattern matching (Java 21+) — no default needed
double area(Shape shape) {
    return switch (shape) {
        case Circle c    -> Math.PI * c.radius() * c.radius();
        case Rectangle r -> r.width() * r.height();
        case Triangle t  -> 0.5 * t.base * t.height;
    };
}

// non-sealed: explicitly opens the hierarchy back up
sealed interface Vehicle permits Car, Truck, OpenVehicle {}
non-sealed class OpenVehicle implements Vehicle {}  // others can extend OpenVehicle
```

**Revision point:** Permitted subtypes must be in the same package (or module). They must be `final`, `sealed`, or `non-sealed`. Sealed interfaces naturally pair with records as permitted subtypes.

---

### Pattern Matching for switch (Preview)

**Introduced:** Java 17 | **Status:** Preview (JEP 406) → Final in Java 21

- **What:** Switch can match on types, not just constants. Combines `instanceof` and switch.

```java
// Java 17 preview — requires --enable-preview
Object obj = getResult();
String formatted = switch (obj) {
    case Integer i -> "Integer: " + i;
    case String s  -> "String: " + s;
    case null      -> "null";
    default        -> "Other: " + obj.getClass().getSimpleName();
};
```

> See Java 21 for the final, stable version with guarded patterns.

---

## Standard Library

### Enhanced Pseudo-Random Number Generators

**Introduced:** Java 17 | **Status:** Final (JEP 356)

- **What:** New `RandomGenerator` interface and factory for interchangeable PRNG algorithms (LXM, Xoshiro, Xoroshiro families).
- **Why:** `java.util.Random` is synchronized (bad for concurrent use) and uses a single algorithm. The new API separates interface from implementation.

```java
// New interface-based approach
RandomGenerator rng = RandomGenerator.of("L64X128MixRandom");
int roll = rng.nextInt(1, 7);           // 1 to 6 inclusive
double prob = rng.nextDouble();
long nextLong = rng.nextLong(100);

// Jump/leap for parallel random streams
RandomGenerator.JumpableGenerator jumpable =
        (RandomGenerator.JumpableGenerator) RandomGenerator.of("Xoshiro256PlusPlus");

// Replacement for ThreadLocalRandom in concurrent code
RandomGenerator.SplittableGenerator splittable =
        RandomGeneratorFactory.of("L64X256MixRandom").create();
```

**Key algorithm classes:**

| Algorithm | Use Case |
|-----------|---------|
| `Random` | Legacy — avoid in new code |
| `SecureRandom` | Cryptographic — tokens, passwords |
| `ThreadLocalRandom` | Per-thread random in concurrent code |
| `SplittableRandom` | Parallel streams, divide-and-conquer |
| `L64X128MixRandom` | General purpose (new, fast) |

---

## JVM

### Restore Always-Strict Floating-Point Semantics

**Introduced:** Java 17 | **Status:** Final (JEP 306)

- **What:** Floating-point operations are always strictly IEEE 754. The `strictfp` modifier is now a no-op.
- **Why:** Java originally required `strictfp` for reproducible floating-point results. Modern processors consistently follow IEEE 754, making `strictfp` redundant.

**Revision point:** Remove `strictfp` from code — it compiles but generates a deprecation warning.

---

### Strongly Encapsulate JDK Internals (Full Enforcement)

**Introduced:** Java 17 | **Status:** Final (JEP 403)

- **What:** Unlike Java 16 (which could be overridden via `--illegal-access`), Java 17 completely removes the `--illegal-access` option.
- **Why:** Final enforcement of module encapsulation.

```bash
# This flag no longer exists in Java 17 — will cause JVM startup error
# java --illegal-access=permit ...  ← REMOVED

# Use --add-opens instead for specific cases
java --add-opens java.base/java.lang=ALL-UNNAMED -jar app.jar
```

**Revision point:** Before migrating from Java 11 to 17, check all dependencies for `--illegal-access` warnings. Update frameworks: Spring Boot 2.6+, Hibernate 5.6+, Lombok 1.18.20+ all support Java 17 without `--add-opens`.

---

### New macOS Rendering Pipeline (Metal)

**Introduced:** Java 17 | **Status:** Final (JEP 382)

- **What:** Java 2D on macOS now uses Apple's Metal API instead of the deprecated OpenGL.
- **Why:** Apple deprecated OpenGL; Java needs a supported rendering pipeline for macOS.
- **Example:** No code change — applies to Java desktop/GUI applications.

---

### macOS/AArch64 (Apple Silicon) Port

**Introduced:** Java 17 | **Status:** Final (JEP 391)

- **What:** Java 17 provides first-class support for macOS on Apple Silicon (ARM64).
- **Why:** Apple M1/M2/M3 Macs need a native JDK port for best performance.

**Revision point:** Always install the ARM64 JDK on Apple Silicon. The x86 JDK runs via Rosetta but is slower and uses more memory.

---

## Removed

| Item | Notes |
|------|-------|
| Applet API | Removed (JEP 398). Browsers dropped Java plugin support years ago |
| RMI Activation System | Removed (JEP 407) |
| Experimental AOT and JIT Compiler (Graal from JDK) | Removed (JEP 410). Use standalone GraalVM for AOT |
| `SecurityManager` | Deprecated (JEP 411) → Removed in Java 24 |

---

## Why Java 17 Matters (Migration Summary)

Java 17 is the dominant LTS in production. Spring Boot 3.x requires Java 17. Key things that change from Java 11:

| Area | Change |
|------|--------|
| Language | Records, Sealed Classes, Pattern `instanceof`, Switch Expressions, Text Blocks all final |
| JVM | `--illegal-access` removed — must fix all reflection violations |
| Performance | Improved G1, ZGC, Shenandoah all stable |
| Apple Silicon | Native JDK on M-series Macs |
| Dependencies | Update: Spring Boot 3.x, Hibernate 6.x, Lombok 1.18.26+ |

# Java 23 — September 2024

Generational ZGC becomes the default. Markdown Javadoc. Primitive type patterns in preview. String Templates officially withdrawn.

---

## GC

### Generational ZGC — Default

**Introduced:** Java 21 (opt-in) | **Status:** Default in Java 23 (JEP 474)

- **What:** Generational ZGC is now enabled by default when using ZGC.
- **Why:** Generational collection (young/old generations) improves throughput for typical workloads while maintaining ZGC's low-latency characteristics.

```bash
# Java 23 — generational ZGC is now the default
java -XX:+UseZGC MyApp   # automatically uses generational mode

# To use non-generational (legacy) ZGC — not recommended
java -XX:+UseZGC -XX:-ZGenerational MyApp
```

---

## Developer Tools

### Markdown Documentation Comments

**Introduced:** Java 23 | **Status:** Final (JEP 467)

- **What:** Javadoc comments can now be written in Markdown instead of HTML.
- **Why:** Markdown is more readable and writable than HTML-based Javadoc.

```java
/**
 * Processes a payment for the given order.
 *
 * ## Parameters
 * - `orderId` — the unique order identifier
 * - `amount` — the amount in cents (must be > 0)
 *
 * ## Returns
 * A `PaymentResult` containing the transaction ID.
 *
 * ## Throws
 * - `PaymentException` if the payment gateway rejects the request
 *
 * ## Example
 * ```java
 * var result = processor.process("order-123", 4999);
 * System.out.println(result.transactionId());
 * ```
 */
public PaymentResult process(String orderId, long amount) { ... }
```

**Revision point:** Use `///` (three forward slashes) for Markdown Javadoc comments instead of `/** */`. IDE tooling support is being rolled out — IntelliJ IDEA 2024.3+ supports it.

---

## Language — Preview

### Primitive Types in Patterns (Preview)

**Introduced:** Java 23 | **Status:** Preview (JEP 455) → Preview 2 in Java 24

- **What:** Primitive types (`int`, `long`, `double`, etc.) can now be used in `instanceof` patterns and switch cases.
- **Why:** Previously, pattern matching only worked with reference types. Primitives required boxing.

```java
// instanceof with primitive type
Object score = 95;
if (score instanceof int i) {         // no unboxing needed
    System.out.println("Grade: " + gradeFor(i));
}

// Switch on primitives with patterns
double measurement = getSensorReading();
String status = switch (measurement) {
    case double d when d < 0.0  -> "Invalid";
    case double d when d < 36.5 -> "Low";
    case double d when d > 37.5 -> "High";
    default                     -> "Normal";
};

// Primitive type pattern in switch on Object
Object value = getValue();
switch (value) {
    case int i    -> handleInt(i);
    case double d -> handleDouble(d);
    case String s -> handleString(s);
    default       -> handleOther(value);
}
```

**Revision point:** This feature closes the gap between primitive and reference types in pattern matching. Currently preview — do not use in production without `--enable-preview`.

---

### Implicitly Declared Classes and Instance Main (Preview 3)

**Introduced:** Java 21 (preview) | **Status:** Preview 3 in Java 23 (JEP 477) → Final in Java 24

Minor refinements. Instance `main()` without `static` and without class declaration:

```java
// No class declaration, no static, no String[] args
void main() {
    System.out.println("Hello!");
}
```

---

### Flexible Constructor Bodies (Preview 2)

**Introduced:** Java 22 (preview) | **Status:** Preview 2 in Java 23 (JEP 482) → may finalize in Java 24/25

```java
class ValidatedEntity {
    final int value;

    ValidatedEntity(int value) {
        // Validation before super() — preview feature
        if (value < 0) throw new IllegalArgumentException("Negative: " + value);
        super();
        this.value = value;
    }
}
```

---

### Module Import Declarations (Preview)

**Introduced:** Java 23 | **Status:** Preview (JEP 476) → Preview 2 in Java 24 (JEP 494)

- **What:** `import module java.base;` imports all public types exported by a module in a single statement.
- **Why:** Reduces verbose `import` lists when using many classes from a module.

```java
// Import all types exported by java.base in one line
import module java.base;

// Now you can use without individual imports:
// List, Map, Set, Stream, Optional, Path, Files, etc.

void main() {
    var list = List.of("a", "b", "c");
    var path = Path.of("/tmp/data.txt");
    var opt  = Optional.of("hello");
}
```

---

### Stream Gatherers (Preview 2)

**Introduced:** Java 22 (preview) | **Status:** Preview 2 in Java 23 (JEP 473) → Final in Java 24

Minor refinements. See Java 22 and Java 24 for details.

---

## Removed

| Item | Notes |
|------|-------|
| Windows 32-bit x86 Port | Removed (JEP 479). Was deprecated in Java 21 |

---

## Withdrawn

| Feature | Notes |
|---------|-------|
| String Templates | Officially withdrawn after Java 21 preview. The design was reconsidered. No replacement timeline confirmed. Do not use the preview from Java 21 |

---

## Deprecated

| Item | Notes |
|------|-------|
| `sun.misc.Unsafe` memory-access methods | Deprecated for removal (JEP 471). Use `VarHandle` or FFM API instead |

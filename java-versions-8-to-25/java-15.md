# Java 15 — September 2020

Text Blocks finalized. Sealed Classes introduced as preview. ZGC and Shenandoah became production-ready. Nashorn removed.

---

## Language Features — Final

### Text Blocks (Final)

**Introduced:** Java 13 (preview) | **Status:** Final in Java 15 (JEP 378)

- **What:** Multi-line string literals with automatic indentation management.

```java
// SQL — clean, readable, no string concatenation
String sql = """
        SELECT u.id, u.name, u.email,
               o.id AS order_id, o.total
        FROM users u
        LEFT JOIN orders o ON o.user_id = u.id
        WHERE u.active = true
          AND o.status = 'SHIPPED'
        ORDER BY o.created_at DESC
        LIMIT 50
        """;

// JSON payload for tests
String jsonBody = """
        {
            "username": "alice",
            "password": "secret",
            "rememberMe": true
        }
        """;

// HTML template
String html = """
        <!DOCTYPE html>
        <html>
        <body>
            <p>Hello, %s!</p>
        </body>
        </html>
        """.formatted(username);
```

**Revision point:** The closing `"""` controls indentation. Place it at the leftmost column to preserve all content; indent it to strip common leading spaces. Text blocks always end with a newline if `"""` is on a separate line.

---

## Language Features — Preview

### Sealed Classes

**Introduced:** Java 15 | **Status:** Preview → Final in Java 17 (JEP 409)

- **What:** A `sealed` class restricts which classes can extend it. Permitted subclasses must be in the same package or module.
- **Why:** Enables closed type hierarchies — the compiler knows all subtypes, enabling exhaustive pattern matching.

```java
// Sealed hierarchy for domain events
sealed interface PaymentEvent
    permits PaymentSucceeded, PaymentFailed, PaymentRefunded {}

record PaymentSucceeded(String paymentId, double amount)  implements PaymentEvent {}
record PaymentFailed(String paymentId, String reason)     implements PaymentEvent {}
record PaymentRefunded(String paymentId, double amount)   implements PaymentEvent {}

// All subtypes known at compile time — exhaustive switch (Java 17+ pattern switch)
String describe(PaymentEvent event) {
    return switch (event) {
        case PaymentSucceeded s -> "Paid: " + s.amount();
        case PaymentFailed    f -> "Failed: " + f.reason();
        case PaymentRefunded  r -> "Refunded: " + r.amount();
        // No default needed — compiler knows all permitted types
    };
}
```

**Permitted subclasses must be:**
- `final` — no further extension
- `sealed` — further restricted extension
- `non-sealed` — open for extension (explicitly breaks the seal)

**Revision point:** Sealed classes are the foundation of pattern matching for switch. Without sealed, the compiler cannot guarantee exhaustiveness. Records are implicitly `final` and work naturally as permitted subtypes.

---

### Records — Preview 2

**Introduced:** Java 14 (preview) | **Status:** Preview 2 in Java 15 — refinements

Minor refinements:
- Records can declare local record classes inside methods.
- Records can be generic.
- Records can implement sealed interfaces.

```java
// Generic record
record Pair<A, B>(A first, B second) {}
Pair<String, Integer> p = new Pair<>("hello", 42);

// Local record (inside a method)
void process(List<String> names) {
    record NameLength(String name, int length) {}
    names.stream()
         .map(n -> new NameLength(n, n.length()))
         .forEach(System.out::println);
}
```

---

## Hidden Classes

### Hidden Classes

**Introduced:** Java 15 | **Status:** Final (JEP 371)

- **What:** Classes that cannot be used directly by bytecode; intended for framework use.
- **Why:** Frameworks generating code (dynamic proxies, lambda bytecode, Groovy/Kotlin closures) can create classes that are GC-eligible when the framework is done with them.
- **Example:** Used internally by the JVM for lambda implementation and by frameworks like Spring CGLib. Not for application code.

**Revision point:** Lambda expressions in Java are implemented using hidden classes (not anonymous inner classes, as was the case before Java 8). This is why lambdas are more efficient and GC-friendly than anonymous inner classes.

---

## JVM and GC

### ZGC — Production Ready

**Introduced:** Java 11 (experimental) | **Status:** Production-ready in Java 15 (JEP 377)

- **What:** ZGC now supported on Linux, macOS, and Windows (all major platforms). No longer experimental.
- **Why:** Sub-millisecond pause times, regardless of heap size. Scales to multi-terabyte heaps.

```bash
java -XX:+UseZGC -Xmx8g -Xms8g MyApp

# Target pause time (ZGC tries to stay below this)
java -XX:+UseZGC -XX:ZCollectionInterval=5 MyApp

# Java 21+: Generational ZGC (even better throughput)
java -XX:+UseZGC -XX:+ZGenerational MyApp
```

**Revision point:** ZGC is the best choice for latency-sensitive services (REST APIs, gRPC). G1 is still the default and suits most workloads well.

---

### Shenandoah GC — Production Ready

**Introduced:** Java 12 (experimental) | **Status:** Production-ready in Java 15 (JEP 379)

- **What:** Concurrent, low-pause GC maintained by Red Hat. Compacts the heap concurrently.
- **Why:** Similar goals to ZGC. Shenandoah may have better throughput in some workloads.

```bash
java -XX:+UseShenandoahGC MyApp
```

---

### Biased Locking Deprecated

**Introduced:** Java 15 | **Status:** Deprecated (JEP 374) — disabled by default in Java 15, removed in Java 21

- **What:** Biased locking was an optimization for single-threaded lock usage — eliminated CAS operations when a lock was always acquired by the same thread.
- **Why:** Modern processors have cheap CAS operations. Biased locking overhead (revocation) often outweighs its benefits.

**Revision point:** Remove `-XX:+UseBiasedLocking` from production JVM flags. It is a no-op from Java 21.

---

## Cryptography

### Edwards-Curve Digital Signature Algorithm (EdDSA)

**Introduced:** Java 15 | **Status:** Final (JEP 339)

- **What:** EdDSA (Ed25519, Ed448) is a modern, high-performance digital signature algorithm.
- **Why:** More secure and faster than RSA; used in modern TLS, SSH, and JWT (ES256).

```java
KeyPairGenerator kpg = KeyPairGenerator.getInstance("Ed25519");
KeyPair kp = kpg.generateKeyPair();

Signature sig = Signature.getInstance("Ed25519");
sig.initSign(kp.getPrivate());
sig.update("hello".getBytes());
byte[] signature = sig.sign();

sig.initVerify(kp.getPublic());
sig.update("hello".getBytes());
boolean valid = sig.verify(signature);  // true
```

---

## Removed

| Item | Notes |
|------|-------|
| Nashorn JavaScript Engine | Removed (JEP 372). Deprecated in Java 11. Use GraalVM JS if needed |
| `--Xverify:none` and `--noverify` flags | Removed — bytecode verification is always on |

---

## Deprecated

| Item | Notes |
|------|-------|
| RMI Activation System | Deprecated for removal (JEP 385). Removed in Java 17 |

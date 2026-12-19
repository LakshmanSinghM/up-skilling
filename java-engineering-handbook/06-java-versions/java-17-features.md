# Java 17 Features (LTS)

## 1. Overview
Java 17 (September 2021, LTS) finalized **Sealed Classes** (JEP 409), added the **Enhanced PRNG (`RandomGenerator`)** API (JEP 356), removed `--illegal-access` via **strong encapsulation** (JEP 403), ported Java natively to **macOS/AArch64**, and serves as the baseline for Spring Boot 3.x.

## 2. Why It Matters
Strong encapsulation (JEP 403) breaks older reflection-heavy libraries (`--illegal-access=permit` throws a fatal startup error in 17), making dependency upgrades (Hibernate 5.6+/6, Lombok 1.18.22+) mandatory during Java 11 → 17 migrations.

## 3. Internal Working
- **Sealed Classes:** Emit a `PermittedSubclasses` attribute in `.class` bytecode, verified at class loading time so unauthorized subclasses cannot be loaded even dynamically.
- **Strict Floating-Point (`strictfp`):** Modern x86/ARM hardware enforces IEEE 754 naturally, making `strictfp` redundant.

## 4. Code Implementation
```java
package com.example.versions;

import java.util.random.RandomGenerator;

public class Java17FeaturesDemo {

    // Closed domain hierarchy — permitted subtypes must be final, sealed, or non-sealed
    public sealed interface PaymentResult permits Approved, Declined {}
    public record Approved(String authCode) implements PaymentResult {}
    public record Declined(String reason) implements PaymentResult {}

    public static void main(String[] args) {
        RandomGenerator rng = RandomGenerator.of("L64X128MixRandom");
        System.out.println("Token suffix: " + rng.nextInt(1000, 9999));
    }
}
```

## 5. Engineering Decisions
- Combine **`sealed interface` + `record` subtypes** for algebraic domain models (API responses, state-machine events, command results).
- Use `RandomGenerator` (`L64X128MixRandom`) for simulations/IDs; keep `SecureRandom` strictly for cryptographic tokens/keys.

## 6. Common Problems
- Failing builds/tests with `InaccessibleObjectException: Unable to make field private ... accessible: module java.base does not "opens java.lang" to unnamed module`—fix by upgrading libraries or explicitly adding `--add-opens` only as a temporary bridge.

## 7. Production Perspective
- Java 17 is the minimum requirement for Spring Boot 3.x and Hibernate 6.x. Note that **Pattern Matching for `switch`** was only *Preview* in Java 17 (finalized in Java 21)—do not ship it in Java 17 production builds.

## 8. Related Topics
- [java-12-to-16-features.md](java-12-to-16-features.md)
- [java-21-features.md](java-21-features.md)

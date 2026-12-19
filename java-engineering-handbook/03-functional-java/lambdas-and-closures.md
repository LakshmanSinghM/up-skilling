# Lambdas and Closures

## 1. Overview

Lambdas are anonymous function expressions compiled to `invokedynamic` call sites and linked lazily via `LambdaMetafactory` at runtime—NOT compiled to anonymous inner classes. Local variables captured by a lambda must be **effectively final**.

---

## 2. Why It Matters

Understanding `invokedynamic` explains why stateless lambdas allocate zero objects per call, why `this` inside a lambda refers to the enclosing class (unlike anonymous classes), and why capturing mutable local variables won't compile.

---

## 3. Internal Working

### Bytecode: Anonymous Inner Class vs Lambda
- **Anonymous class:** `javac` generates a separate `Outer$1.class` file on disk and allocates a new heap object every time the code executes.
- **Lambda:** `javac` emits a private static/instance synthetic method (`lambda$main$0`) plus an `invokedynamic` instruction. At runtime, `LambdaMetafactory` generates a hidden class in memory once:
  - **Stateless (non-capturing) lambda:** Returns a singleton instance—zero per-invocation heap allocation!
  - **Capturing lambda:** Allocates a small wrapper instance holding the captured values.

### Why Local Variables Must Be Effectively Final
Local variables live on the thread's **stack frame**, which disappears when the method returns, whereas the lambda may execute later on another thread. Java copies the local variable's value into the lambda object; disallowing reassignment prevents confusing divergence between the stack variable and the copied value.

---

## 4. Code Implementation

```java
package com.example.functional;

import java.util.concurrent.atomic.AtomicInteger;

public class LambdaClosuresDemo {
    private int instanceCounter = 0; // heap field — CAN be mutated inside lambda

    public Runnable createTask(int factor) { // factor is effectively final
        int offset = 10;                    // effectively final (never reassigned)

        // offset = 20; // <-- uncommenting breaks compilation inside lambda!

        // If you genuinely need thread-safe mutation across calls, use AtomicInteger
        AtomicInteger calls = new AtomicInteger(0);

        return () -> {
            // 'this' refers to LambdaClosuresDemo instance, NOT the lambda!
            instanceCounter++;
            int count = calls.incrementAndGet();
            System.out.println("Result=" + (factor + offset) + ", calls=" + count);
        };
    }
}
```

---

## 5. Engineering Decisions

- Keep lambdas short (1–5 lines). Extract multi-line logic into a well-named private method and pass a method reference (`this::processOrder`).
- Never use `AtomicInteger` or single-element arrays (`int[] sum = {0}`) inside a lambda as a hack to mutate state in `stream().forEach(...)`—use `map()`/`reduce()`/`sum()` instead.

---

## 6. Common Problems

- **Shadowing mistake:** Unlike anonymous classes, a lambda cannot declare a local variable with the same name as an enclosing local variable.
- **Serialized lambdas:** Lambdas implementing `Serializable` break across minor code edits because synthetic method names change; avoid serializing lambdas.

---

## 7. Production Perspective

- Non-capturing lambdas are safe in hot paths (`Map.computeIfAbsent`, `Optional.orElseThrow`? Wait: `orElseThrow(() -> new NotFoundException(id))` captures `id`, allocating a tiny object only when evaluated, or small lambda capture—which is trivial for G1 young gen, whereas eager `orElse(new ...)` always allocates the fallback object!).

---

## 8. Related Topics

- [functional-interfaces.md](functional-interfaces.md)
- [method-references.md](method-references.md)
- [Module 05 — Bytecode and JIT](../05-jvm-internals/bytecode-and-jit.md)

# Java 20 — March 2023

Continuation of Project Loom previews. Scoped Values incubator. All major features carried forward for finalization in Java 21.

---

## Concurrency

### Virtual Threads — Preview 2

**Introduced:** Java 19 (preview) | **Status:** Preview 2 in Java 20 (JEP 436) → Final in Java 21

Refinements and stabilization. API unchanged from Java 19. See Java 21 for the final stable version.

```java
// Same API as Java 19 — finalizing in Java 21
try (var executor = Executors.newVirtualThreadPerTaskExecutor()) {
    executor.submit(() -> handleRequest(request));
}
```

---

### Structured Concurrency — Incubator 2

**Introduced:** Java 19 (incubator) | **Status:** Incubator 2 in Java 20 (JEP 437)

Minor API refinements. See Java 21 for preview and Java 24 for final version.

---

### Scoped Values (Incubator)

**Introduced:** Java 20 | **Status:** Incubator (JEP 429) → Preview in Java 21 → Final in Java 24

- **What:** An immutable, thread-local-like value that can be shared across threads without passing it through every method call. Unlike `ThreadLocal`, scoped values are immutable and have a bounded lifetime.
- **Why:** `ThreadLocal` values leak memory when threads are pooled and accumulated implicit state. `ScopedValue` has a clear scope and works efficiently with virtual threads.

```java
// Java 20 incubator (API may change)
static final ScopedValue<String> CURRENT_USER = ScopedValue.newInstance();

// Bind a value for the duration of a lambda
ScopedValue.where(CURRENT_USER, "alice").run(() -> {
    processRequest();     // can read CURRENT_USER here
    callService();        // and in any method called from here
});

// Read the value from anywhere in the call stack within the scope
void processRequest() {
    String user = CURRENT_USER.get();  // "alice"
}

// Unlike ThreadLocal — cannot be set after binding (immutable)
// Unlike ThreadLocal — scope is bounded (not forever)
// Unlike ThreadLocal — works efficiently with virtual threads
```

**Revision point:** `ScopedValue` is the replacement for `ThreadLocal` in virtual-thread-based code. It carries context (like authentication, tracing) through call chains without threading it through every method parameter.

---

## Language

### Record Patterns — Preview 2

**Introduced:** Java 19 (preview) | **Status:** Preview 2 in Java 20 (JEP 432) → Final in Java 21

Minor refinements (see Java 21 for final).

---

### Pattern Matching for switch — Preview 4

**Introduced:** Java 17 (preview) | **Status:** Preview 4 in Java 20 (JEP 433) → Final in Java 21

Minor refinements to exhaustiveness rules and guarded patterns (see Java 21 for final).

---

## Foreign APIs

### Foreign Function & Memory API — Preview 2

**Introduced:** Java 19 (preview) | **Status:** Preview 2 in Java 20 (JEP 434) → Final in Java 22

API stabilization continues. See Java 22 for final version.

---

## Note

Java 20 was a consolidation release. All major features were previews or incubators destined for finalization in Java 21 (LTS). There are no Java-20-specific final features beyond what was already in Java 19.

> If you are on Java 19 or 20, upgrade directly to Java 21 (LTS) for all stable features.

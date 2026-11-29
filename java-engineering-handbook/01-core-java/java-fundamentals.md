# Java Fundamentals

## 1. Overview

Java source code compiles to platform-independent bytecode, which the JVM interprets and JIT-compiles to native code at runtime. Java has a strict type system (primitives and references), and always passes values — never references — to methods.

---

## 2. Why It Matters

Misunderstanding the compilation model leads to confusion about class loading failures and version mismatches. Misunderstanding pass-by-value is the most common source of incorrect object mutation bugs in Java.

---

## 3. Internal Working

### JDK / JRE / JVM

```
JDK
├── JRE
│   ├── JVM          ← executes bytecode
│   └── Class Libraries (java.lang, java.util, java.io, ...)
└── Developer Tools  ← javac, javap, jstack, jmap, jconsole
```

- **JDK**: Everything needed to compile and run Java.
- **JRE**: Everything needed to run Java (not develop).
- **JVM**: The runtime engine. Loads, verifies, and executes bytecode. Manages memory and GC.

### Compilation and Execution

```
Source (.java)
    ↓ javac
Bytecode (.class)
    ↓ java (JVM)
    ├── ClassLoader loads .class
    ├── Bytecode verifier checks validity
    ├── Interpreter executes bytecode
    └── JIT compiles hot paths to native code
```

The JVM uses tiered compilation:
- **Tier 0**: Interpreter — first execution.
- **Tier 1–3**: C1 compiler — fast compilation with basic optimizations.
- **Tier 4**: C2 compiler — aggressive optimizations on hot methods (inlining, loop unrolling, escape analysis).

### Primitive Types vs Reference Types

| Category | Types | Storage | Default Value |
|----------|-------|---------|---------------|
| Primitive | `byte`, `short`, `int`, `long`, `float`, `double`, `char`, `boolean` | Stack (if local) or object field | 0, 0.0, false, '\u0000' |
| Reference | All class instances, arrays, interfaces | Heap (object), Stack (reference variable) | `null` |

Primitive variables hold the value directly.
Reference variables hold a pointer (memory address) to the object on the heap.

```java
int x = 42;              // x holds the value 42 on the stack
String s = "hello";      // s holds a reference (address) to a String object on the heap
```

### Pass-by-Value — Always

Java is strictly pass-by-value. This means:
- For primitives: the value is copied.
- For reference types: the reference (pointer) is copied, not the object.

```java
package com.example.fundamentals;

public class PassByValueDemo {

    static void modifyPrimitive(int n) {
        n = 100;  // only modifies the local copy
    }

    static void modifyReference(StringBuilder sb) {
        sb.append(" world");  // modifies the object the reference points to
    }

    static void reassignReference(StringBuilder sb) {
        sb = new StringBuilder("new");  // only changes the local copy of the reference
    }

    public static void main(String[] args) {
        int x = 10;
        modifyPrimitive(x);
        System.out.println(x);  // 10 — unchanged

        StringBuilder sb = new StringBuilder("hello");
        modifyReference(sb);
        System.out.println(sb);  // "hello world" — object was mutated

        reassignReference(sb);
        System.out.println(sb);  // "hello world" — caller's reference unchanged
    }
}
```

### static and final

**`static`**: Belongs to the class, not any instance. Loaded once when the class is initialized. Shared across all instances.

**`final`**:
- On a variable: cannot be reassigned after initialization (but the referenced object can still be mutated).
- On a method: cannot be overridden.
- On a class: cannot be subclassed.

```java
package com.example.fundamentals;

public class StaticFinalDemo {

    static int instanceCount = 0;        // shared across all instances
    final String id;                      // set once per instance

    StaticFinalDemo(String id) {
        this.id = id;
        instanceCount++;
    }

    // final reference — cannot be reassigned, but the list can be modified
    final java.util.List<String> tags = new java.util.ArrayList<>();
}
```

### Variable Scope and Access Modifiers

| Modifier | Same Class | Same Package | Subclass | Anywhere |
|----------|-----------|-------------|----------|---------|
| `private` | ✓ | ✗ | ✗ | ✗ |
| (default) | ✓ | ✓ | ✗ | ✗ |
| `protected` | ✓ | ✓ | ✓ | ✗ |
| `public` | ✓ | ✓ | ✓ | ✓ |

---

## 4. Code Implementation

### JVM Lifecycle Example

```java
package com.example.fundamentals;

// This class demonstrates class initialization order
public class ClassInitDemo {

    // 1. Static fields initialized first, in order
    static final String ENV = System.getProperty("env", "dev");
    static int counter = 0;

    // 2. Static initializer block runs next
    static {
        System.out.println("Class loaded: " + ENV);
        counter = 10;
    }

    // 3. Instance fields initialized per object creation
    final String name;
    int value;

    // 4. Constructor runs last
    ClassInitDemo(String name, int value) {
        this.name = name;
        this.value = value;
        counter++;
    }

    public static void main(String[] args) {
        // main() is the JVM entry point: public static void main(String[] args)
        System.out.println("Counter before: " + counter);  // 10
        new ClassInitDemo("first", 1);
        new ClassInitDemo("second", 2);
        System.out.println("Counter after: " + counter);   // 12
    }
}
```

### Type System and Default Values

```java
package com.example.fundamentals;

public class TypeDefaultsDemo {

    // Instance fields have default values
    byte b;        // 0
    short s;       // 0
    int i;         // 0
    long l;        // 0L
    float f;       // 0.0f
    double d;      // 0.0d
    char c;        // '\u0000'
    boolean flag;  // false
    String str;    // null

    public static void main(String[] args) {
        TypeDefaultsDemo demo = new TypeDefaultsDemo();
        System.out.println(demo.i);    // 0
        System.out.println(demo.str);  // null
        System.out.println(demo.flag); // false

        // Local variables have NO default value — must be explicitly assigned
        int local;
        // System.out.println(local); // compile error: variable local might not have been initialized
    }
}
```

---

## 5. Engineering Decisions

**When to use primitives vs wrapper types:**
- Use primitives (`int`, `long`, `double`) for performance-critical code, local variables, and fields that cannot be null.
- Use wrapper types (`Integer`, `Long`, `Double`) when nullability is required, when using collections (which cannot hold primitives), or when working with generics.

**When to use `static`:**
- For utility methods that do not need instance state (`Math.abs()`, `Collections.sort()`).
- For constants (`static final`).
- Avoid mutable static state — it creates shared state across threads and makes testing difficult.

**When to use `final`:**
- Use `final` on fields where immutability is intended — it makes concurrency safer and signals intent.
- Use `final` on method parameters to prevent accidental reassignment.
- Use `final` on classes when the class should not be extended (security, design contracts).

---

## 6. Common Problems

**Problem: Assuming pass-by-reference**
```java
static void clearList(java.util.List<String> list) {
    list = new java.util.ArrayList<>();  // does NOT clear the caller's list
}
// Fix: list.clear() instead of reassigning
```

**Problem: Static mutable state in multi-threaded applications**
```java
// WRONG: shared mutable counter without synchronization
static int requestCount = 0;
// All threads read and write this — data race

// Fix: use AtomicInteger or synchronize access
static java.util.concurrent.atomic.AtomicInteger requestCount = new java.util.concurrent.atomic.AtomicInteger(0);
```

**Problem: Integer overflow without casting**
```java
long millis = 60 * 60 * 24 * 365 * 1000;  // WRONG: int arithmetic overflows
long correct = 60L * 60 * 24 * 365 * 1000; // correct: first operand is long
```

---

## 7. Production Perspective

- **JVM startup time**: Spring Boot applications have significant startup time because the JVM loads thousands of classes. Use GraalVM Native Image or CRaC (Coordinated Restore at Checkpoint) in Java 21+ to reduce startup in production containers.
- **JVM flags at startup**: Always set explicit heap bounds (`-Xms`, `-Xmx`) in production. Without them, the JVM uses defaults that may be too small or too large for containers.
- **Class loading in microservices**: Each service has its own JVM. Class loading and initialization happen independently. Static state is not shared between services.
- **final for thread safety**: `final` fields that are written in constructors are safely published to other threads without synchronization, by the JMM. This is why immutable objects are inherently thread-safe.

---

## 8. Related Topics

- [memory-and-references.md](memory-and-references.md) — Stack and heap details, reference types
- [wrapper-classes-and-types.md](wrapper-classes-and-types.md) — Autoboxing, Integer cache
- [generics.md](generics.md) — Type system extension: type parameters and erasure
- [Module 05 — JVM Internals](../05-jvm-internals/README.md) — Class loading, bytecode, GC, JIT in depth

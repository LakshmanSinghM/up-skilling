# Class Loading

## 1. Overview

The JVM loads classes dynamically on first active use through a three-stage pipeline—**Loading → Linking (Verify, Prepare, Resolve) → Initialization**—governed by a hierarchical **Parent Delegation Model**.

---

## 2. Why It Matters

Understanding ClassLoaders explains `NoClassDefFoundError` vs `ClassNotFoundException`, Spring Boot fat-JAR `LaunchedClassLoader` isolation, why hot-redeploy leaks Metaspace, and static initialization order traps.

---

## 3. Internal Working

### Built-in ClassLoader Hierarchy (Java 9+)
1. **Bootstrap ClassLoader** (native C++): Loads core JDK modules (`java.base`, `java.lang.*`). `String.class.getClassLoader()` returns `null`.
2. **Platform ClassLoader** (replaced Java 8 Extension ClassLoader): Loads standard platform modules (`java.sql`, `java.xml`).
3. **Application (System) ClassLoader:** Loads application classpath (`-cp` / `-jar`) and module path.

### Parent Delegation Model
Before loading a class, a ClassLoader delegates upward to its parent first. Only if the parent cannot find the class does the child attempt to load it—preventing malicious user code from replacing `java.lang.String`.

### Three Phases
1. **Loading:** Read `.class` bytes into Metaspace and create `java.lang.Class<?>` object on the heap.
2. **Linking:**
   - *Verify:* Ensures valid bytecode structure and stack safety.
   - *Prepare:* Allocates static fields with **default zero values** (`0`, `null`, `false`).
   - *Resolve:* Replaces symbolic references in constant pool with direct memory pointers.
3. **Initialization (`<clinit>`):** Executes `static` field assignments and `static {}` blocks **once, thread-safely** (protected by an internal JVM initialization lock).

---

## 4. Code Implementation

```java
package com.example.jvm;

public class ClassLoadingDemo {
    public static void main(String[] args) throws ClassNotFoundException {
        System.out.println("String loader:  " + String.class.getClassLoader());           // null (Bootstrap)
        System.out.println("SQL loader:     " + java.sql.Connection.class.getClassLoader()); // PlatformClassLoader
        System.out.println("App loader:     " + ClassLoadingDemo.class.getClassLoader()); // AppClassLoader

        // Class.forName(name, false, loader) loads WITHOUT running static {} initializers!
        Class<?> loaded = Class.forName(
            "com.example.jvm.ClassLoadingDemo",
            false,
            ClassLoadingDemo.class.getClassLoader()
        );
        System.out.println("Loaded without init: " + loaded.getSimpleName());
    }
}
```

---

## 5. Engineering Decisions

- **Uniqueness rule:** In the JVM, a class's runtime identity is `(fullyQualifiedName, definingClassLoader)`. Two instances of the same `.class` loaded by two different ClassLoaders throw `ClassCastException: Foo cannot be cast to Foo`!

---

## 6. Common Problems

- **`ClassNotFoundException` vs `NoClassDefFoundError`:**
  - `ClassNotFoundException`: Checked exception—explicit dynamic load (`Class.forName`) failed to find the `.class` on classpath.
  - `NoClassDefFoundError`: Error—class was present at compile time (or failed `<clinit>` earlier with `ExceptionInInitializerError`), and subsequent reference fails to resolve it!
- **Deadlock in `<clinit>`:** Never spawn threads and `join()` inside a `static {}` block—can deadlock against the JVM's class initialization lock.
- **Metaspace Leak in Dynamic ClassLoaders:** Holding even one instance or `ThreadLocal` referencing a class from an unloaded `URLClassLoader` prevents GC of the entire ClassLoader and all its Metaspace classes.

---

## 7. Production Perspective

- Spring Boot's executable JAR uses `LaunchedURLClassLoader` to load nested JARs inside `BOOT-INF/lib/` without unpacking them to disk.
- AppCDS / AOT Class Loading (Java 10/13/24) pre-parses and maps class metadata directly into memory to slash Spring Boot cold-start times.

---

## 8. Related Topics

- [jvm-architecture.md](jvm-architecture.md)
- [Module 01 — Reflection and Annotations](../01-core-java/reflection-and-annotations.md)

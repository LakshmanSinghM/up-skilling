# Reflection and Annotations

## 1. Overview

The Reflection API lets you inspect and manipulate classes, fields, methods, and constructors at runtime. Annotations are metadata attached to code elements, readable at runtime or compile time. Together they power Spring's dependency injection, Hibernate's ORM mapping, Jackson's serialization, and JUnit's test runner — all without the user writing any setup code.

---

## 2. Why It Matters

Frameworks like Spring and Hibernate are entirely built on reflection and annotations. Understanding how they work explains why Spring beans have lifecycle constraints, why `@Transactional` does not work on private methods, and why Lombok requires annotation processing rather than runtime reflection.

---

## 3. Internal Working

### Reflection

The JVM maintains a class descriptor (the `Class<?>` object) for every loaded class. `Class` objects are created by the ClassLoader when a class is first loaded and cached for the lifetime of the ClassLoader. Reflection APIs (`getDeclaredMethod`, `getDeclaredField`, etc.) query this descriptor.

**Performance cost:** Reflection bypasses compiler optimizations. `Method.invoke()` is significantly slower than a direct call — typically 2–10× slower for the first few hundred invocations. The JVM JIT can optimize repeated reflective calls, but it takes longer to warm up.

**Access control:** By default, reflection respects access modifiers. `setAccessible(true)` bypasses them. Java 9+ requires `--add-opens` to call `setAccessible(true)` on JDK internal classes.

### Annotation Processing

Annotations have a retention policy:
- `@Retention(RetentionPolicy.SOURCE)` — visible only in source, discarded at compile time (e.g., `@Override`, `@SuppressWarnings`).
- `@Retention(RetentionPolicy.CLASS)` — stored in `.class` file but not loaded at runtime (default). Used by bytecode tools.
- `@Retention(RetentionPolicy.RUNTIME)` — available at runtime via reflection. Required for framework annotations (`@Autowired`, `@Entity`, `@Test`).

---

## 4. Code Implementation

### Class Inspection

```java
package com.example.reflection;

import java.lang.reflect.*;
import java.util.Arrays;

public class ClassInspectionDemo {
    public static void main(String[] args) throws Exception {

        Class<?> clazz = Class.forName("com.example.reflection.User");

        // Basic class info
        System.out.println(clazz.getName());          // com.example.reflection.User
        System.out.println(clazz.getSimpleName());    // User
        System.out.println(clazz.getSuperclass());    // class java.lang.Object
        System.out.println(Arrays.toString(clazz.getInterfaces())); // interfaces

        // Fields — getDeclaredFields() gets ALL fields (incl. private)
        //          getFields() gets only PUBLIC (incl. inherited)
        for (Field field : clazz.getDeclaredFields()) {
            System.out.printf("Field: %-20s type: %s%n",
                    field.getName(), field.getType().getSimpleName());
        }

        // Methods
        for (Method method : clazz.getDeclaredMethods()) {
            System.out.printf("Method: %-20s returns: %s%n",
                    method.getName(), method.getReturnType().getSimpleName());
        }

        // Constructors
        for (Constructor<?> ctor : clazz.getDeclaredConstructors()) {
            System.out.println("Constructor params: " +
                    Arrays.toString(ctor.getParameterTypes()));
        }
    }
}

class User {
    private Long id;
    private String name;
    private String email;

    public User(Long id, String name, String email) {
        this.id = id;
        this.name = name;
        this.email = email;
    }

    public Long getId()     { return id; }
    public String getName() { return name; }
}
```

### Invoking Private Methods and Accessing Private Fields

```java
package com.example.reflection;

import java.lang.reflect.*;

public class PrivateAccessDemo {
    public static void main(String[] args) throws Exception {

        User user = new User(1L, "Alice", "alice@example.com");
        Class<?> clazz = user.getClass();

        // Access private field
        Field nameField = clazz.getDeclaredField("name");
        nameField.setAccessible(true);  // bypass private access
        System.out.println(nameField.get(user));  // "Alice"
        nameField.set(user, "Bob");               // mutate private field
        System.out.println(nameField.get(user));  // "Bob"

        // Invoke private method
        // (hypothetical private method)
        Method method = clazz.getDeclaredMethod("validate");
        method.setAccessible(true);
        method.invoke(user);  // invoke with no args

        // Create instance via reflection
        Constructor<?> ctor = clazz.getDeclaredConstructor(Long.class, String.class, String.class);
        User newUser = (User) ctor.newInstance(2L, "Charlie", "charlie@example.com");
        System.out.println(newUser.getName());  // "Charlie"
    }
}
```

### Custom Annotations

```java
package com.example.annotations;

import java.lang.annotation.*;
import java.lang.reflect.*;

// Define annotation — must have RUNTIME retention for reflection access
@Retention(RetentionPolicy.RUNTIME)
@Target({ElementType.TYPE, ElementType.METHOD, ElementType.FIELD})
public @interface Audited {
    String action() default "ACCESS";
    boolean logResult() default false;
}

// Another annotation — for field-level metadata
@Retention(RetentionPolicy.RUNTIME)
@Target(ElementType.FIELD)
public @interface Sensitive {
    // marker annotation — presence alone is the signal
}
```

```java
package com.example.annotations;

import java.lang.reflect.*;

@Audited(action = "CREATE", logResult = true)
public class PaymentService {

    @Sensitive
    private String apiKey = "sk-secret-key-123";

    @Audited(action = "PROCESS")
    public String processPayment(String amount) {
        return "Payment processed: " + amount;
    }
}

// Reading annotations at runtime
class AnnotationProcessor {
    public static void inspectClass(Class<?> clazz) {

        // Class-level annotation
        if (clazz.isAnnotationPresent(Audited.class)) {
            Audited audited = clazz.getAnnotation(Audited.class);
            System.out.println("Class action: " + audited.action());
            System.out.println("Log result:   " + audited.logResult());
        }

        // Field-level
        for (Field field : clazz.getDeclaredFields()) {
            if (field.isAnnotationPresent(Sensitive.class)) {
                System.out.println("Sensitive field: " + field.getName());
            }
        }

        // Method-level
        for (Method method : clazz.getDeclaredMethods()) {
            if (method.isAnnotationPresent(Audited.class)) {
                Audited a = method.getAnnotation(Audited.class);
                System.out.println("Method " + method.getName() + " → action: " + a.action());
            }
        }
    }

    public static void main(String[] args) {
        inspectClass(PaymentService.class);
    }
}
```

### Practical: Simple Dependency Injection via Reflection

```java
package com.example.annotations;

import java.lang.annotation.*;
import java.lang.reflect.*;
import java.util.*;

@Retention(RetentionPolicy.RUNTIME)
@Target(ElementType.FIELD)
@interface Inject {}

// Minimal IoC container — illustrates what Spring does internally
class SimpleContainer {

    private final Map<Class<?>, Object> registry = new HashMap<>();

    public <T> void register(Class<T> type, T instance) {
        registry.put(type, instance);
    }

    @SuppressWarnings("unchecked")
    public <T> T get(Class<T> type) throws Exception {
        T instance = (T) registry.get(type);
        if (instance == null) {
            instance = type.getDeclaredConstructor().newInstance();
            registry.put(type, instance);
        }
        // Inject @Inject-annotated fields
        for (Field field : type.getDeclaredFields()) {
            if (field.isAnnotationPresent(Inject.class)) {
                field.setAccessible(true);
                Object dependency = get(field.getType());
                field.set(instance, dependency);
            }
        }
        return instance;
    }
}

// Example usage
class EmailService {
    public void send(String to, String msg) {
        System.out.println("Email to " + to + ": " + msg);
    }
}

class OrderService {
    @Inject
    private EmailService emailService;  // injected by container

    public void placeOrder(String customer) {
        // Spring @Autowired works identically to this
        emailService.send(customer, "Order confirmed!");
    }
}
```

---

## 5. Engineering Decisions

**Use reflection when:**
- Writing framework/library code that must work with user-defined types (serialization, ORM, DI containers).
- Testing private methods that cannot be refactored to package-private.
- Building annotation-driven processors or validators.

**Avoid reflection in hot code paths:**
- Reflection bypasses JIT inlining. `Method.invoke()` in a tight loop is a performance problem.
- Cache `Method`, `Field`, `Constructor` objects — lookup is expensive; invocation is cheaper.

**Annotation alternatives:**
- **Compile-time annotation processing** (APT): runs during `javac`, generates code without runtime overhead. Used by Lombok, MapStruct, Dagger.
- **Bytecode generation**: Spring uses CGLIB/ByteBuddy to generate proxy subclasses instead of pure reflection. Much faster at runtime.

---

## 6. Common Problems

**`@Transactional` on private methods does not work:**
```java
@Service
class OrderService {
    @Transactional
    private void saveOrder() { ... }  // NO EFFECT
    // Spring creates a proxy subclass — it cannot override private methods
    // Fix: make the method package-private or public
}
```

**Calling `setAccessible(true)` blocked in Java 17+:**
```java
// Requires --add-opens java.base/java.lang=ALL-UNNAMED in Java 17+
Field f = String.class.getDeclaredField("value");
f.setAccessible(true);  // InaccessibleObjectException without --add-opens
```

**Reflection not finding methods on superclass:**
```java
// getDeclaredMethods() only returns methods declared in THIS class
// Use getMethod() (public only, includes inherited) or walk superclass chain
Class<?> c = clazz;
while (c != null) {
    for (Method m : c.getDeclaredMethods()) { ... }
    c = c.getSuperclass();
}
```

---

## 7. Production Perspective

- Spring uses reflection to inject beans, process `@Transactional`, `@Cacheable`, and `@Async`. This is why these annotations do not work when called from within the same bean — the proxy is bypassed.
- Hibernate uses reflection to read and write entity fields (bypassing getters/setters). This is why entities need a no-arg constructor and fields cannot be `final`.
- Jackson uses reflection to serialize/deserialize. `@JsonProperty`, `@JsonIgnore`, `@JsonSerialize` are all read at runtime via annotation reflection.
- In GraalVM Native Image, reflection must be declared at build time (`reflect-config.json`) — the runtime class graph is fixed. Frameworks like Micronaut and Quarkus use compile-time annotation processing to avoid runtime reflection.

---

## 8. Related Topics

- [java-fundamentals.md](java-fundamentals.md) — Class loading, static initialization
- [generics.md](generics.md) — Type erasure limits reflection on generic types
- [Module 05 — JVM Internals](../05-jvm-internals/README.md) — Class loading and class descriptors
- [Module 09 — Spring Integration](../09-spring-integration/README.md) — Spring proxy mechanisms, AOP

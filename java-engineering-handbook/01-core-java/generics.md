# Generics

## 1. Overview

Generics allow classes, interfaces, and methods to operate on parameterized types, providing compile-time type safety without runtime type overhead. Java generics use **type erasure** — generic type information is removed at compile time and replaced with bounds. At runtime, all generic types become their erasure (`Object`, or the bound type).

---

## 2. Why It Matters

Type erasure explains why `instanceof List<String>` does not compile, why you cannot create `new T[]`, and why raw types are dangerous. Wildcards (`? extends T`, `? super T`) are misunderstood in every codebase — PECS clarifies when to use each.

---

## 3. Internal Working

### Type Erasure

The compiler:
1. Checks type parameters at compile time (type safety).
2. Replaces all type parameters with their erasure in the bytecode:
   - Unbounded `T` → `Object`.
   - Bounded `T extends Comparable<T>` → `Comparable`.
3. Inserts cast instructions where needed.
4. Generates bridge methods for covariant return types in inheritance.

```java
// Source code
List<String> list = new ArrayList<>();
list.add("hello");
String s = list.get(0);

// Compiled bytecode (approximate)
List list = new ArrayList();
list.add("hello");
String s = (String) list.get(0);  // cast inserted by compiler
```

After erasure, `List<String>` and `List<Integer>` are the **same class** at runtime: `java.util.ArrayList`.

### Why `instanceof List<String>` Does Not Compile

There is no `List<String>` class at runtime — only `List`. The compiler rejects `instanceof List<String>` because there is nothing to check. Use `instanceof List<?>` or `instanceof List` (raw).

### Why `new T()` and `new T[]` Do Not Work

The JVM needs to know the actual class to instantiate. After erasure, `T` is just `Object` — the JVM does not know what class to construct. Work around with factory suppliers: `Supplier<T>`.

---

## 4. Code Implementation

### Generic Classes and Methods

```java
package com.example.generics;

import java.util.ArrayList;
import java.util.List;
import java.util.function.Supplier;

// Generic class with bounded type parameter
public class Repository<T extends Identifiable> {

    private final List<T> store = new ArrayList<>();

    public void save(T entity) {
        store.add(entity);
    }

    public T findById(long id) {
        return store.stream()
                .filter(e -> e.getId() == id)
                .findFirst()
                .orElse(null);
    }

    // Generic method — type parameter declared before return type
    public static <E> List<E> repeat(E element, int times) {
        List<E> result = new ArrayList<>(times);
        for (int i = 0; i < times; i++) {
            result.add(element);
        }
        return result;
    }

    // Workaround for new T() — use a Supplier
    public static <T> T createNew(Supplier<T> factory) {
        return factory.get();
    }

    interface Identifiable {
        long getId();
    }
}
```

### Bounded Type Parameters

```java
package com.example.generics;

import java.util.List;

public class BoundedTypesDemo {

    // T extends Comparable<T>: T must have a natural ordering
    public static <T extends Comparable<T>> T max(T a, T b) {
        return a.compareTo(b) >= 0 ? a : b;
    }

    // Multiple bounds: T extends both Comparable and Cloneable
    public static <T extends Comparable<T> & Cloneable> T clampedMax(T a, T b) {
        return a.compareTo(b) >= 0 ? a : b;
    }

    // Upper-bounded wildcard: ? extends Number means "some subtype of Number"
    // Can read elements (they are at least Number), cannot write (don't know exact type)
    public static double sumList(List<? extends Number> list) {
        double sum = 0;
        for (Number n : list) {
            sum += n.doubleValue();
        }
        return sum;
    }

    public static void main(String[] args) {
        System.out.println(max("apple", "banana"));    // banana
        System.out.println(max(42, 17));               // 42

        List<Integer> ints = List.of(1, 2, 3);
        List<Double> doubles = List.of(1.5, 2.5);
        System.out.println(sumList(ints));     // 6.0
        System.out.println(sumList(doubles));  // 4.0
    }
}
```

### PECS — Producer Extends, Consumer Super

```java
package com.example.generics;

import java.util.ArrayList;
import java.util.List;

public class PECSDemo {

    // PRODUCER EXTENDS: source from which you READ elements
    // "Give me a list of some type that extends Number — I'll read Numbers from it"
    public static void printNumbers(List<? extends Number> source) {
        for (Number n : source) {        // reads as Number — safe
            System.out.println(n);
        }
        // source.add(1);  // COMPILE ERROR — can't write, don't know exact type
    }

    // CONSUMER SUPER: destination into which you WRITE elements
    // "Give me a list of some supertype of Integer — I'll write Integers into it"
    public static void addIntegers(List<? super Integer> destination) {
        destination.add(1);  // safe — Integer is-a T (T is Integer or a supertype)
        destination.add(2);
        // Integer n = destination.get(0);  // COMPILE ERROR — can only read as Object
    }

    // Classic use: copy from producer to consumer
    public static <T> void copy(List<? extends T> source, List<? super T> destination) {
        for (T element : source) {
            destination.add(element);
        }
    }

    public static void main(String[] args) {
        List<Integer> integers = List.of(1, 2, 3);
        List<Double>  doubles  = List.of(1.5, 2.5);

        printNumbers(integers);  // works — Integer extends Number
        printNumbers(doubles);   // works — Double extends Number

        List<Number> target = new ArrayList<>();
        addIntegers(target);     // works — Number is a supertype of Integer

        List<Integer> src  = new ArrayList<>(List.of(1, 2, 3));
        List<Number>  dest = new ArrayList<>();
        copy(src, dest);         // copies Integer elements into Number list
        System.out.println(dest); // [1, 2, 3]
    }
}
```

### Wildcard Capture and Unbounded Wildcard

```java
package com.example.generics;

import java.util.List;

public class WildcardDemo {

    // Unbounded wildcard: accepts any List regardless of type parameter
    // Can only read as Object, cannot write (except null)
    public static void printSize(List<?> list) {
        System.out.println("Size: " + list.size());
        for (Object element : list) {
            System.out.println(element);
        }
    }

    // Raw type (avoid): removes all generic type safety
    @SuppressWarnings("rawtypes")
    public static void rawType(List list) {
        list.add("anything");  // compiles with warning — unsafe
        Object item = list.get(0);
    }
}
```

---

## 5. Engineering Decisions

**When to use `<T>`:**
- When you need to enforce a type relationship between inputs and outputs (e.g., `T max(T a, T b)`).
- When the same logic applies uniformly to any type.

**When to use `<? extends T>`:**
- When a parameter is a source/producer — you read from it.
- APIs that accept `Collection<? extends SomeType>` are more flexible than `Collection<SomeType>`.

**When to use `<? super T>`:**
- When a parameter is a sink/consumer — you write to it.
- `Comparator<? super T>` accepts comparators for T and any supertype of T.

**Avoid raw types:**
- Raw types (`List`, `Map`) bypass generic type checking. The compiler warns about them. Use `List<?>` when you genuinely don't know or care about the type parameter.

**Type tokens for runtime type access:**
- When runtime type info is needed (e.g., Jackson deserialization), pass a `Class<T>` or `TypeReference<T>` explicitly. The framework cannot recover the type parameter at runtime due to erasure.

---

## 6. Common Problems

**ClassCastException from heap pollution:**
```java
// Mixing raw types and generics creates heap pollution — CCE at an unexpected location
@SuppressWarnings("unchecked")
List<String> strings = (List<String>) (List) List.of(1, 2, 3);  // raw cast
String s = strings.get(0);  // ClassCastException here — not where the bad cast was
```

**Cannot create generic arrays:**
```java
// COMPILE ERROR
T[] array = new T[10];

// WORKAROUND: unchecked cast (with @SuppressWarnings) or use List<T> instead
@SuppressWarnings("unchecked")
T[] array = (T[]) new Object[10];
```

**Static methods and class-level type parameters:**
```java
class Box<T> {
    // COMPILE ERROR: cannot reference T in static context
    // static T defaultValue() { return null; }

    // CORRECT: declare its own type parameter
    static <E> E defaultValue() { return null; }
}
```

**Autoboxing with generics:**
```java
List<Integer> list = new ArrayList<>();
list.add(5);           // autoboxing int → Integer
int val = list.get(0); // unboxing Integer → int — both happen silently
// In a tight loop: use int[] or IntStream instead to avoid boxing overhead
```

---

## 7. Production Perspective

- Spring Framework uses generics extensively: `Repository<T, ID>`, `ResponseEntity<T>`, `Optional<T>`, `CompletableFuture<T>`. Understanding generics is prerequisite for reading Spring source code.
- Jackson uses `TypeReference<T>` to pass runtime type information for deserialization to generic types: `objectMapper.readValue(json, new TypeReference<List<User>>() {})`.
- In JPA, `JpaRepository<Entity, Id>` is a generic interface. Spring Data generates proxy implementations at runtime, using the type parameters to construct queries.
- Do not use raw types in any new code. If you see `@SuppressWarnings("unchecked")` without a comment explaining why, treat it as a code smell to investigate.

---

## 8. Related Topics

- [java-fundamentals.md](java-fundamentals.md) — Type system fundamentals
- [Module 02 — Collections](../02-collections/README.md) — JCF is fully generic
- [Module 03 — Functional Java](../03-functional-java/README.md) — `Function<T, R>`, `Predicate<T>` are generic functional interfaces
- [Module 05 — JVM Internals](../05-jvm-internals/README.md) — Type erasure at the bytecode level

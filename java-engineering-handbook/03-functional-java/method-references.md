# Method References

## 1. Overview

Method references (`::`) are compact shorthand expressions for lambdas that merely delegate to an existing method or constructor. Java defines four exact forms: static, bound instance, unbound (arbitrary) instance, and constructor references.

---

## 2. Why It Matters

Reading and writing `String::isBlank` vs `s -> s.isBlank()` improves readability, and understanding bound vs unbound instance references prevents confusing compiler mismatches when an instance method takes 0 args vs 1 arg.

---

## 3. Internal Working

At bytecode level, method references compile to `invokedynamic` calling `LambdaMetafactory` just like lambdas, targeting the referenced method via a `MethodHandle` (`REF_invokeStatic`, `REF_invokeVirtual`, `REF_newInvokeSpecial`)—with one subtle difference: **bound instance references (`expr::method`) evaluate `expr` eagerly** when the reference is created, throwing NPE immediately if `expr` is `null`!

---

## 4. Code Implementation

```java
package com.example.functional;

import java.util.*;
import java.util.function.*;

public class MethodReferencesDemo {
    public static void main(String[] args) {
        List<String> names = List.of("  alice ", " bob");

        // 1. Static method: ClassName::staticMethod
        Function<String, Integer> parse = Integer::parseInt;

        // 2. Bound instance method: specificObject::instanceMethod
        // (Target object is captured at creation time; arg count matches method params)
        String prefix = "User: ";
        UnaryOperator<String> addPrefix = prefix::concat;

        // 3. Unbound (arbitrary) instance method: ClassName::instanceMethod
        // (First functional interface arg becomes the receiver 'this'!)
        List<String> cleaned = names.stream()
                .map(String::strip)       // s -> s.strip()
                .map(String::toUpperCase) // s -> s.toUpperCase()
                .toList();

        // Two-arg unbound: BiPredicate<String, String> = (s, arg) -> s.startsWith(arg)
        BiPredicate<String, String> startsWith = String::startsWith;

        // 4. Constructor reference: ClassName::new (or ArrayType[]::new)
        Supplier<List<String>> listFactory = ArrayList::new;
        IntFunction<String[]> arrayFactory = String[]::new;
        String[] arr = cleaned.toArray(String[]::new);
        System.out.println(Arrays.toString(arr));
    }
}
```

---

## 5. Engineering Decisions

- Prefer method references whenever the lambda body is a single direct call without extra parameter manipulation.
- Keep a lambda (`x -> x.toString()`) only if ambiguity exists between static and instance overloads (e.g., `Integer::toString` has both `static toString(int)` and instance `toString()`).

---

## 6. Common Problems

- **Null receiver in bound reference:** `User u = null; Supplier<String> s = u::getName;` throws `NullPointerException` *when `s` is assigned*, not when `s.get()` is called!
- **Ambiguity:** `Object::toString` vs `String::valueOf` when a class defines both static and 0-arg instance overloads of the same method name.

---

## 7. Production Perspective

- `Predicate.not(String::isBlank)` (Java 11+) exists specifically so negated filters can still use readable method references without writing `s -> !s.isBlank()`.

---

## 8. Related Topics

- [lambdas-and-closures.md](lambdas-and-closures.md)
- [functional-interfaces.md](functional-interfaces.md)

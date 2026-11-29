# Wrapper Classes and Types

## 1. Overview

Java wrapper classes (`Integer`, `Long`, `Double`, etc.) box primitive values into heap objects. The JVM performs this conversion automatically (autoboxing/unboxing). Critical traps: the Integer cache, NullPointerException from unboxing null, and performance cost of unnecessary boxing. For monetary values, `BigDecimal` is mandatory. Enum is a full class with strong identity guarantees.

---

## 2. Why It Matters

Autoboxing is silent — the compiler inserts it invisibly. This causes unexpected `NullPointerException`, incorrect `==` comparisons, and hidden allocation overhead in hot paths. Monetary calculations with `double` or `float` produce incorrect results due to floating-point representation.

---

## 3. Internal Working

### Autoboxing and Unboxing

The compiler transforms:
```java
Integer x = 42;         // autoboxing:   Integer.valueOf(42)
int y = x;              // unboxing:     x.intValue()
```

This happens automatically when:
- Assigning a primitive to a wrapper variable (or vice versa).
- Passing a primitive to a method expecting a wrapper (or vice versa).
- Using primitives in a collection (`List<Integer>`).
- Performing arithmetic on a wrapper type (triggers unboxing).

### Integer Cache

`Integer.valueOf(int)` uses a cache for values in the range **-128 to 127** (inclusive). The same `Integer` object is returned for every call within that range. Outside this range, a new object is always allocated.

This range is a JVM requirement for the lower bound. The upper bound can be extended with `-XX:AutoBoxCacheMax=<n>`, but this is non-standard and discouraged.

```
Integer.valueOf(100) ──→ cached object at index 228 (100 + 128)
Integer.valueOf(100) ──→ SAME cached object

Integer.valueOf(500) ──→ new Integer(500)
Integer.valueOf(500) ──→ new Integer(500)   (different object)
```

### BigDecimal Internals

`BigDecimal` stores the number as an arbitrary-precision `BigInteger` significand and a `scale` (the number of digits to the right of the decimal point). No rounding errors from binary floating-point.

---

## 4. Code Implementation

### Autoboxing Traps

```java
package com.example.types;

public class AutoboxingTrapsDemo {

    public static void main(String[] args) {

        // TRAP 1: Integer cache boundary
        Integer a = 127;
        Integer b = 127;
        System.out.println(a == b);   // true  — same cached object

        Integer c = 128;
        Integer d = 128;
        System.out.println(c == d);   // false — different heap objects
        System.out.println(c.equals(d)); // true — correct comparison

        // TRAP 2: NullPointerException from unboxing null
        Integer nullable = null;
        // int result = nullable + 1;  // NullPointerException at runtime
        // The unboxing calls nullable.intValue() — NPE on null

        // Safe pattern: check before using in arithmetic
        int result = nullable != null ? nullable + 1 : 0;

        // TRAP 3: Hidden allocation in loops
        Long sum = 0L;
        for (long i = 0; i < 1_000_000; i++) {
            sum += i;  // unboxes sum, adds i, boxes result back — 1M allocations
        }
        // Fix: use primitive long
        long sum2 = 0L;
        for (long i = 0; i < 1_000_000; i++) {
            sum2 += i;  // pure primitive — no allocation
        }

        // TRAP 4: equals vs == on wrappers in conditional expressions
        Integer x = 300;
        Integer y = 300;
        System.out.println(x > y);   // true/false — unboxes both, fine
        System.out.println(x == y);  // false — reference comparison, not value
        // Always: use x.equals(y) or x.intValue() == y.intValue()
    }
}
```

### BigDecimal for Monetary Calculations

```java
package com.example.types;

import java.math.BigDecimal;
import java.math.RoundingMode;

public class BigDecimalDemo {

    public static void main(String[] args) {

        // WHY NOT double:
        double d1 = 0.1 + 0.2;
        System.out.println(d1);              // 0.30000000000000004 — wrong

        // CORRECT: BigDecimal
        BigDecimal b1 = new BigDecimal("0.1");
        BigDecimal b2 = new BigDecimal("0.2");
        BigDecimal sum = b1.add(b2);
        System.out.println(sum);             // 0.3 — exact

        // WRONG: constructing from double inherits the floating-point error
        BigDecimal wrong = new BigDecimal(0.1);
        System.out.println(wrong);  // 0.1000000000000000055511151231257827021181583404541015625

        // CORRECT: always construct from String or use BigDecimal.valueOf()
        BigDecimal correct1 = new BigDecimal("0.1");
        BigDecimal correct2 = BigDecimal.valueOf(0.1);  // uses Double.toString(0.1) = "0.1"

        // Arithmetic
        BigDecimal price = new BigDecimal("99.95");
        BigDecimal taxRate = new BigDecimal("0.18");
        BigDecimal tax = price.multiply(taxRate).setScale(2, RoundingMode.HALF_UP);
        BigDecimal total = price.add(tax);
        System.out.println("Tax:   " + tax);   // 17.99
        System.out.println("Total: " + total); // 117.94

        // Division — always specify scale and rounding to avoid ArithmeticException
        BigDecimal result = new BigDecimal("10").divide(new BigDecimal("3"), 4, RoundingMode.HALF_UP);
        System.out.println(result);  // 3.3333

        // Comparison: use compareTo(), not equals()
        // equals() considers scale: new BigDecimal("2.0").equals(new BigDecimal("2.00")) is FALSE
        // compareTo() compares mathematical value: returns 0 for equal values regardless of scale
        BigDecimal x = new BigDecimal("2.0");
        BigDecimal y = new BigDecimal("2.00");
        System.out.println(x.equals(y));       // false — different scale
        System.out.println(x.compareTo(y));    // 0    — same value
    }
}
```

### Enum Internals

```java
package com.example.types;

public enum OrderStatus {

    PENDING("Order received, not yet processed"),
    PROCESSING("Order is being fulfilled"),
    SHIPPED("Order dispatched"),
    DELIVERED("Order delivered to customer"),
    CANCELLED("Order cancelled");

    private final String description;

    // Enum constructor — private by default
    OrderStatus(String description) {
        this.description = description;
    }

    public String getDescription() { return description; }

    // Enum can have abstract methods — each constant provides implementation
    public boolean isFinal() {
        return this == DELIVERED || this == CANCELLED;
    }
}

class EnumUsageDemo {
    public static void main(String[] args) {

        OrderStatus status = OrderStatus.SHIPPED;

        // name() returns the enum constant name as a String
        System.out.println(status.name());     // "SHIPPED"

        // ordinal() returns the position (0-indexed) — do NOT use for persistence
        System.out.println(status.ordinal());  // 2

        // valueOf() converts a String to enum constant
        OrderStatus fromString = OrderStatus.valueOf("PENDING");
        System.out.println(fromString);        // PENDING

        // values() returns all constants in declaration order
        for (OrderStatus s : OrderStatus.values()) {
            System.out.println(s.name() + " — " + s.getDescription());
        }

        // Enum in switch
        String label = switch (status) {
            case PENDING, PROCESSING -> "In Progress";
            case SHIPPED             -> "On the Way";
            case DELIVERED           -> "Done";
            case CANCELLED           -> "Cancelled";
        };
        System.out.println(label);  // "On the Way"

        // Singleton pattern: enum guarantees exactly one instance per constant
        // Even across classloaders and serialization
        System.out.println(status == OrderStatus.SHIPPED);  // true — safe reference comparison
    }
}
```

### Number Types Reference

```java
package com.example.types;

import java.math.BigInteger;

public class NumberTypesDemo {
    public static void main(String[] args) {

        // Primitive ranges
        System.out.println(Byte.MIN_VALUE + " to " + Byte.MAX_VALUE);     // -128 to 127
        System.out.println(Short.MIN_VALUE + " to " + Short.MAX_VALUE);   // -32768 to 32767
        System.out.println(Integer.MIN_VALUE + " to " + Integer.MAX_VALUE); // -2^31 to 2^31-1
        System.out.println(Long.MIN_VALUE + " to " + Long.MAX_VALUE);       // -2^63 to 2^63-1

        // BigInteger for numbers beyond long range
        BigInteger factorial = BigInteger.ONE;
        for (int i = 2; i <= 50; i++) {
            factorial = factorial.multiply(BigInteger.valueOf(i));
        }
        System.out.println("50! = " + factorial);  // exact, no overflow
    }
}
```

---

## 5. Engineering Decisions

**Use primitives when:**
- Working with numeric fields in hot code paths.
- Writing performance-critical computation (loops, aggregations, counters).
- The value cannot be null.

**Use wrappers when:**
- The value must be nullable (optional fields, database nullable columns).
- Working with generic collections (`List<Long>`, `Map<String, Integer>`).
- Using JPA entity fields (JPA uses `null` to represent unset state).

**Use `BigDecimal` when:**
- Representing money, tax, exchange rates, pricing, or any decimal value where precision matters.
- Never use `float` or `double` for money.

**Use Enum when:**
- A field has a fixed set of valid values (status, category, type).
- Prefer `name()` for display, `ordinal()` never for persistence (ordinal changes if the enum order changes). Persist by `name()` or by a dedicated code field.

---

## 6. Common Problems

**Comparing enums with `.equals()` is unnecessary:**
```java
// Both are correct, but == is preferred for enums
// Enum constants are singletons — == always works and is safer (null-safe if both are non-null)
if (status == OrderStatus.PENDING) { ... }     // idiomatic
if (status.equals(OrderStatus.PENDING)) { ... } // works but verbose
```

**Using ordinal() for database persistence:**
```java
// WRONG: if someone adds a new enum constant before SHIPPED, the ordinal of SHIPPED changes
// All existing "2" values in the database now mean the wrong status
@Enumerated(EnumType.ORDINAL)  // WRONG

// CORRECT: persist by name, never by ordinal
@Enumerated(EnumType.STRING)   // CORRECT
```

**Arithmetic on Long wrapper causing NPE:**
```java
Long total = null;
long computed = total + 100;  // NullPointerException — total.longValue() on null
```

---

## 7. Production Perspective

- In Spring Data JPA entity fields that map to nullable database columns, use wrapper types (`Integer`, `Long`) not primitives, so `null` can represent the absent value correctly.
- In REST API DTOs, use wrapper types for optional numeric fields. Primitive `int` defaults to 0 when deserialized from missing JSON — `Integer` deserializes to `null`, making the absent/zero distinction unambiguous.
- Store monetary amounts as `NUMERIC(19, 4)` or `BIGINT` (cents) in the database. Use `BigDecimal` in Java. Never store money as `DOUBLE PRECISION` / `FLOAT`.
- Enum `@JsonValue` / `@JsonCreator` in Jackson: use a custom string code, not the default name, to decouple the JSON contract from the Java identifier.

---

## 8. Related Topics

- [java-fundamentals.md](java-fundamentals.md) — Primitives vs references
- [memory-and-references.md](memory-and-references.md) — Wrapper objects on the heap
- [Module 02 — Collections](../02-collections/README.md) — Collections require wrapper types
- [Module 05 — JVM Internals](../05-jvm-internals/README.md) — Integer cache is part of JVM init

# OOP and Design Principles

## 1. Overview

Java OOP is built on four pillars: encapsulation, inheritance, polymorphism, and abstraction. Beyond syntax, the critical engineering skills are: knowing when to use inheritance vs composition, writing correct `equals`/`hashCode` contracts, and applying SOLID principles to keep code maintainable as it grows.

---

## 2. Why It Matters

Incorrect `equals`/`hashCode` causes objects to silently disappear from `HashSet` or `HashMap`. Overusing inheritance creates rigid hierarchies that are hard to extend. These are the most common OOP mistakes in production Java codebases.

---

## 3. Internal Working

### Dynamic Dispatch (Runtime Polymorphism)

When you call a method on a reference variable, the JVM uses the actual runtime type of the object, not the declared type of the variable, to determine which method to call. This is called virtual dispatch.

```java
Animal a = new Dog();
a.speak();  // calls Dog.speak(), not Animal.speak()
```

The JVM resolves this via the vtable (virtual method table) — a per-class lookup table of method implementations. Each class has its own vtable. The JVM looks up the correct method at runtime.

### Interfaces vs Abstract Classes

| Aspect | Interface | Abstract Class |
|--------|-----------|---------------|
| State | No instance fields (only constants) | Can have instance fields |
| Constructor | No | Yes (not directly instantiated) |
| Method types | Abstract + default + static (Java 8+) | Abstract + concrete |
| Multiple inheritance | Multiple interfaces allowed | Single class only |
| Use case | Define a capability/contract | Define a partial implementation or template |

**Decision rule**: Prefer interfaces for defining behavior contracts. Use abstract classes only when you need to share state or provide a partial implementation that subclasses must complete.

### equals() / hashCode() Contract

The contract (from `Object` Javadoc):
1. **Reflexive**: `x.equals(x)` is `true`.
2. **Symmetric**: `x.equals(y)` ↔ `y.equals(x)`.
3. **Transitive**: if `x.equals(y)` and `y.equals(z)`, then `x.equals(z)`.
4. **Consistent**: repeated calls return the same result if no state changes.
5. **Null-safe**: `x.equals(null)` is always `false`.
6. **hashCode rule**: if `x.equals(y)`, then `x.hashCode() == y.hashCode()`.

**Consequence of breaking the contract**: If two equal objects have different hash codes, one will not be found in a `HashSet` or `HashMap`, because the lookup starts with `hashCode()` to find the bucket, then uses `equals()`. A wrong `hashCode()` sends the lookup to the wrong bucket.

---

## 4. Code Implementation

### Classes, Constructors, and Encapsulation

```java
package com.example.oop;

import java.util.Objects;

public final class Money {

    private final long amountInCents;
    private final String currency;

    public Money(long amountInCents, String currency) {
        if (amountInCents < 0) {
            throw new IllegalArgumentException("Amount cannot be negative");
        }
        this.amountInCents = amountInCents;
        this.currency = Objects.requireNonNull(currency, "Currency must not be null");
    }

    public Money add(Money other) {
        if (!this.currency.equals(other.currency)) {
            throw new IllegalArgumentException("Cannot add different currencies");
        }
        return new Money(this.amountInCents + other.amountInCents, this.currency);
    }

    public long getAmountInCents() { return amountInCents; }
    public String getCurrency()    { return currency; }

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (!(o instanceof Money money)) return false;  // Java 16+ pattern matching
        return amountInCents == money.amountInCents
            && currency.equals(money.currency);
    }

    @Override
    public int hashCode() {
        return Objects.hash(amountInCents, currency);
    }

    @Override
    public String toString() {
        return currency + " " + (amountInCents / 100.0);
    }
}
```

### Inheritance and Polymorphism

```java
package com.example.oop;

// Abstract base — shared state and template behavior
public abstract class PaymentProcessor {

    private final String processorId;

    protected PaymentProcessor(String processorId) {
        this.processorId = processorId;
    }

    // Template method: defines the algorithm, subclasses fill in steps
    public final PaymentResult process(PaymentRequest request) {
        validate(request);
        PaymentResult result = executePayment(request);
        logResult(processorId, result);
        return result;
    }

    protected abstract void validate(PaymentRequest request);
    protected abstract PaymentResult executePayment(PaymentRequest request);

    private void logResult(String id, PaymentResult result) {
        System.out.println("Processor " + id + " result: " + result);
    }

    public String getProcessorId() { return processorId; }
}
```

### Composition Over Inheritance

```java
package com.example.oop;

// WRONG: inheritance for reuse — tight coupling, can't swap implementations
// class AuditableOrderService extends OrderService { ... }

// CORRECT: composition — depends on interfaces, loosely coupled
public class AuditableOrderService {

    private final OrderService delegate;    // the real service
    private final AuditLogger auditLogger;  // the extra behavior

    public AuditableOrderService(OrderService delegate, AuditLogger auditLogger) {
        this.delegate = delegate;
        this.auditLogger = auditLogger;
    }

    public Order createOrder(CreateOrderRequest request) {
        auditLogger.log("Creating order for user: " + request.userId());
        Order order = delegate.createOrder(request);
        auditLogger.log("Order created: " + order.id());
        return order;
    }
}
```

### Interface with Default Methods

```java
package com.example.oop;

public interface Priceable {

    Money getBasePrice();

    // Default method — shared logic without inheritance
    default Money getPriceWithTax(double taxRate) {
        long tax = (long) (getBasePrice().getAmountInCents() * taxRate);
        return new Money(getBasePrice().getAmountInCents() + tax, getBasePrice().getCurrency());
    }
}
```

### SOLID — Practical Examples

```java
package com.example.oop;

// S — Single Responsibility: each class does one thing
// BAD: UserService handles user logic, email sending, PDF export
// GOOD: separate UserService, EmailService, ReportService

// O — Open/Closed: open for extension, closed for modification
interface DiscountStrategy {
    long apply(long priceInCents);
}

class PercentageDiscount implements DiscountStrategy {
    private final double percent;
    PercentageDiscount(double percent) { this.percent = percent; }
    @Override
    public long apply(long price) { return (long)(price * (1 - percent / 100)); }
}

class FixedDiscount implements DiscountStrategy {
    private final long fixedAmount;
    FixedDiscount(long fixedAmount) { this.fixedAmount = fixedAmount; }
    @Override
    public long apply(long price) { return Math.max(0, price - fixedAmount); }
}
// Adding a new discount type does NOT require modifying PricingService

// L — Liskov Substitution: subclass can replace parent without breaking behavior
// If a method accepts PaymentProcessor, any subclass must work correctly there.
// Violation: subclass throws UnsupportedOperationException for inherited methods.

// I — Interface Segregation: don't force clients to depend on methods they don't use
interface Readable  { String read(); }
interface Writable  { void write(String data); }
interface ReadWrite extends Readable, Writable {}
// A read-only client depends on Readable, not on ReadWrite.

// D — Dependency Inversion: depend on abstractions, not concretions
// BAD: class OrderService { private MySQLOrderRepository repo = new MySQLOrderRepository(); }
// GOOD:
interface OrderRepository { Order findById(long id); }
class OrderService {
    private final OrderRepository repository;  // injected, any impl works
    OrderService(OrderRepository repository) { this.repository = repository; }
}
```

### Object Copying — Shallow vs Deep

```java
package com.example.oop;

import java.util.ArrayList;
import java.util.List;

public class CopyDemo {

    static class ShoppingCart implements Cloneable {
        List<String> items;

        ShoppingCart(List<String> items) {
            this.items = items;
        }

        // Shallow copy: same List reference — shared between original and clone
        @Override
        protected ShoppingCart clone() throws CloneNotSupportedException {
            return (ShoppingCart) super.clone();
        }

        // Deep copy: new List with same content — independent
        ShoppingCart deepCopy() {
            return new ShoppingCart(new ArrayList<>(this.items));
        }
    }

    public static void main(String[] args) throws Exception {
        ShoppingCart original = new ShoppingCart(new ArrayList<>(List.of("apple", "bread")));

        ShoppingCart shallow = original.clone();
        shallow.items.add("milk");
        System.out.println(original.items);  // [apple, bread, milk] — both affected!

        ShoppingCart deep = original.deepCopy();
        deep.items.add("eggs");
        System.out.println(original.items);  // [apple, bread, milk] — unaffected
    }
}
```

---

## 5. Engineering Decisions

**Inheritance vs composition:**
- Use inheritance only when the subclass truly IS-A type of the parent and when substitutability holds (Liskov).
- Use composition (HAS-A) when you want to reuse behavior without being locked into a class hierarchy.
- Composition is easier to test, easier to change, and avoids the fragile base class problem.

**Abstract class vs interface:**
- Use an interface when multiple unrelated classes need to share a contract.
- Use an abstract class when there is shared state or a common algorithm skeleton.

**Records (Java 16+) for data classes:**
- Use `record` instead of manually writing equals/hashCode/toString/constructor for data-carrier classes.
- Records are implicitly `final`, have all fields `private final`, auto-generate accessors, equals, hashCode, toString.

---

## 6. Common Problems

**Breaking equals without updating hashCode:**
```java
// Overrides equals but not hashCode
// Objects that are "equal" land in different HashMap buckets → never found
```

**Mutable fields in equals/hashCode:**
```java
// If a field used in hashCode changes after the object is added to a HashMap,
// the object becomes unfindable — it's now in the wrong bucket.
// Rule: only use immutable fields in equals/hashCode.
```

**Calling overridable methods in constructors:**
```java
class Base {
    Base() { initialize(); }   // calls overridable method
    void initialize() {}
}
class Child extends Base {
    final String name;
    Child(String name) { super(); this.name = name; }  // name is null when initialize() runs
    @Override
    void initialize() { System.out.println(name.length()); }  // NullPointerException
}
```

---

## 7. Production Perspective

- In Spring Boot, beans are almost always interfaces with concrete implementations. This enables swapping implementations in tests (mocking), and is a direct application of Dependency Inversion.
- Domain entities (like `Money`, `OrderId`) should be immutable value objects where possible. This eliminates entire classes of bugs and makes multi-threaded code safer.
- Avoid `instanceof` chains — they indicate a missing polymorphic method. Prefer pattern matching or the Visitor pattern.
- In JPA entities, do not use the auto-generated Lombok `@EqualsAndHashCode` without exclusions. Entities with bi-directional relationships will cause infinite recursion.

---

## 8. Related Topics

- [java-fundamentals.md](java-fundamentals.md) — Primitives, references, pass-by-value
- [generics.md](generics.md) — Generic classes and methods
- [Module 02 — Collections](../02-collections/README.md) — equals/hashCode critical for HashMap
- [Module 10 — Engineering Patterns](../10-engineering-patterns/README.md) — Design patterns built on these OOP concepts

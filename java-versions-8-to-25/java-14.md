# Java 14 — March 2020

Switch Expressions finalized. Records and Pattern Matching for `instanceof` introduced as previews. Helpful NullPointerExceptions landed.

---

## Language Features — Final

### Switch Expressions (Final)

**Introduced:** Java 12 (preview) | **Status:** Final in Java 14 (JEP 361)

- **What:** Switch can be used as an expression returning a value. Arrow (`->`) syntax and `yield` are both available.

```java
// Arrow syntax — no yield needed for single expression
String result = switch (status) {
    case "ACTIVE"   -> "User is active";
    case "INACTIVE" -> "User is inactive";
    case "BANNED"   -> "User is banned";
    default         -> "Unknown status";
};

// Yield for multi-statement blocks
int discount = switch (memberType) {
    case "PREMIUM" -> 20;
    case "GOLD"    -> {
        int base = 15;
        int bonus = calculateBonus();
        yield base + bonus;
    }
    default -> 0;
};

// Switch on enum — exhaustive, no default needed
String label = switch (orderStatus) {
    case PENDING    -> "Awaiting";
    case PROCESSING -> "In Progress";
    case SHIPPED    -> "On the way";
    case DELIVERED  -> "Complete";
    case CANCELLED  -> "Cancelled";
};
```

---

## Language Features — Preview

### Records

**Introduced:** Java 14 | **Status:** Preview → Final in Java 16 (JEP 395)

- **What:** A concise class declaration for immutable data carriers. Automatically generates canonical constructor, accessors, `equals()`, `hashCode()`, and `toString()`.
- **Why:** Eliminates boilerplate for DTOs, value objects, and immutable data models.

```java
// Record declaration
record User(Long id, String name, String email) {}

// Auto-generated:
// - User(Long id, String name, String email)  — canonical constructor
// - Long id()     — accessor (not getId!)
// - String name()
// - String email()
// - equals(), hashCode(), toString()

User user = new User(1L, "Alice", "alice@example.com");
System.out.println(user.name());     // "Alice"
System.out.println(user);           // User[id=1, name=Alice, email=alice@example.com]

// Custom canonical constructor — for validation
record Money(long amountInCents, String currency) {
    Money {   // compact canonical constructor — parameters are already declared
        if (amountInCents < 0) throw new IllegalArgumentException("Negative amount");
        currency = currency.toUpperCase();  // normalize
    }
}

// Custom method in record
record Point(double x, double y) {
    double distance(Point other) {
        double dx = this.x - other.x;
        double dy = this.y - other.y;
        return Math.sqrt(dx * dx + dy * dy);
    }

    // Can add static factory methods
    static Point origin() { return new Point(0, 0); }
}

// Records can implement interfaces
record OrderSummary(String orderId, double total) implements Comparable<OrderSummary> {
    @Override
    public int compareTo(OrderSummary other) {
        return Double.compare(this.total, other.total);
    }
}
```

**Revision point:** Records are implicitly `final`. They cannot extend any class (but can implement interfaces). Fields are always `private final`. Records cannot have instance fields beyond those declared in the header. Use records for DTOs, event objects, query results, and configuration values.

---

### Pattern Matching for instanceof

**Introduced:** Java 14 | **Status:** Preview → Final in Java 16 (JEP 394)

- **What:** Combines `instanceof` check and cast into a single expression. The pattern variable is bound only within the scope where the condition is true.
- **Why:** Eliminates the redundant cast after an `instanceof` check.

```java
// Before Java 14
if (obj instanceof String) {
    String s = (String) obj;  // redundant cast
    System.out.println(s.toUpperCase());
}

// Java 14+ — bind and cast in one step
if (obj instanceof String s) {
    System.out.println(s.toUpperCase());  // s is in scope here
}

// Negation
if (!(obj instanceof String s)) {
    return;  // s is NOT in scope here
}
System.out.println(s.toUpperCase());  // s IS in scope here

// Combined with conditions
if (obj instanceof String s && s.length() > 5) {
    System.out.println("Long string: " + s);
}

// Real-world: deserializing a polymorphic event
void handleEvent(Object event) {
    if (event instanceof OrderCreatedEvent e) {
        processOrderCreated(e.orderId());
    } else if (event instanceof PaymentReceivedEvent e) {
        processPayment(e.amount(), e.currency());
    } else if (event instanceof OrderCancelledEvent e) {
        processCancellation(e.orderId(), e.reason());
    }
}
```

---

### Text Blocks — Preview 2

**Introduced:** Java 13 (preview) | **Status:** Preview 2 in Java 14 — adds two new escape sequences

```java
// \<newline> — suppress the newline (join lines)
String singleLine = """
        SELECT id, name \
        FROM users \
        WHERE active = true""";
// "SELECT id, name FROM users WHERE active = true"

// \s — explicit trailing space (not stripped by compiler)
String aligned = """
        red  \s
        green\s
        blue \s
        """;
```

---

## NullPointerException Improvements

### Helpful NullPointerExceptions

**Introduced:** Java 14 | **Status:** Final (JEP 358) — enabled by default from Java 15

- **What:** NullPointerExceptions now include a detailed message identifying which variable was null and which operation caused the NPE.
- **Why:** Previously, `NullPointerException` gave only a stack trace — no indication of which part of a chained expression was null.

```java
// This code
user.getAddress().getCity().toUpperCase();

// Before Java 14 NPE message:
// NullPointerException at line 42

// Java 14+ NPE message:
// Cannot invoke "String.toUpperCase()" because the return value
// of "Address.getCity()" is null

// Another example
accounts[0].owner.name.toUpperCase();
// Cannot read field "name" because "accounts[0].owner" is null
```

**Enabled by default:** From Java 15. In Java 14, enable with `-XX:+ShowCodeDetailsInExceptionMessages`.

---

## JVM and GC

### JFR Event Streaming

**Introduced:** Java 14 | **Status:** Final (JEP 349)

- **What:** Java Flight Recorder events can now be consumed via a streaming API in real-time, without writing to a file.
- **Why:** Enables continuous monitoring dashboards and alerting without polling `.jfr` files.

```java
try (var rs = new RecordingStream()) {
    rs.enable("jdk.CPULoad").withPeriod(Duration.ofSeconds(1));
    rs.onEvent("jdk.CPULoad", event -> {
        System.out.printf("CPU: %.1f%%%n", event.getFloat("machineTotal") * 100);
    });
    rs.startAsync();
    Thread.sleep(Duration.ofSeconds(10));
}
```

---

### NUMA-Aware Memory Allocation for G1

**Introduced:** Java 14 | **Status:** Final (JEP 345)

- **What:** G1 allocates Eden regions on the NUMA node local to the allocating thread.
- **Why:** On NUMA systems (multi-socket servers), accessing local memory is significantly faster than remote memory.

```bash
java -XX:+UseNUMA -XX:+UseG1GC MyApp
```

---

## Removed

| Item | Notes |
|------|-------|
| CMS (Concurrent Mark Sweep) GC | Removed (JEP 363). Use G1, ZGC, or Shenandoah instead |
| `javadoc` frames-based output | Removed (JEP 357). Modern HTML output only |

---

## Deprecated

| Item | Notes |
|------|-------|
| Parallel Scavenge + Serial Old GC combination | Deprecated for removal (JEP 366) |
| `Thread.suspend()`, `Thread.resume()` | Deprecated for removal |

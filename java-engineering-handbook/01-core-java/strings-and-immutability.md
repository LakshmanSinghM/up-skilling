# Strings and Immutability

## 1. Overview

`String` in Java is immutable — every modification creates a new object. The JVM maintains a string pool (intern pool) to deduplicate string literals. For heavy string building, `StringBuilder` is mandatory. Java 11 added several utility methods that eliminated common third-party dependencies.

---

## 2. Why It Matters

String concatenation inside a loop is one of the most common Java performance mistakes. Understanding the string pool prevents memory waste and incorrect equality checks. `StringBuilder` vs `StringBuffer` is a frequent interview and code review question.

---

## 3. Internal Working

### Immutability

`String` is backed by a `private final byte[]` (since Java 9; `char[]` before that). Once created, that byte array never changes. Operations like `substring()`, `toUpperCase()`, and `replace()` return new `String` objects.

Java 9 introduced **compact strings**: if the content fits in Latin-1 (ISO-8859-1), it is stored as `byte[]` with one byte per character. Only Unicode strings needing UTF-16 use two bytes per character. This halves memory for most ASCII strings.

### String Pool

String literals are automatically interned — the JVM keeps one copy per unique string value in a pool stored in the heap (since Java 7; PermGen before that).

```
"hello" ──→ [String Pool] ──→ single String object "hello"
"hello" ──→ [String Pool] ──→ same object (no new allocation)
new String("hello") ──→ [Heap] ──→ always a new object (bypasses pool)
```

`String.intern()` explicitly puts a string into the pool and returns the pooled reference.

### String Concatenation and the Compiler

In Java 9+, the compiler translates `+` concatenation to `invokedynamic` backed by `StringConcatFactory`. For simple cases, this is efficient. For loops, it still creates intermediate objects on each iteration.

```java
// This in a loop — each iteration creates a new String
String result = "";
for (int i = 0; i < 1000; i++) {
    result += i;  // allocates a new String on every iteration
}

// StringBuilder — single buffer, appended in-place
StringBuilder sb = new StringBuilder();
for (int i = 0; i < 1000; i++) {
    sb.append(i);
}
String result2 = sb.toString();  // one final allocation
```

### StringBuilder vs StringBuffer

| | `StringBuilder` | `StringBuffer` |
|---|---|---|
| Thread safety | No | Yes (synchronized methods) |
| Performance | Faster | Slower (synchronization overhead) |
| Use case | Single-threaded string building | Shared mutable string (rare) |

Use `StringBuilder` by default. `StringBuffer` is almost never needed — if you need thread safety, the design is usually wrong; synchronize at a higher level.

---

## 4. Code Implementation

### Equality: == vs equals()

```java
package com.example.strings;

public class StringEqualityDemo {
    public static void main(String[] args) {

        String a = "hello";
        String b = "hello";
        String c = new String("hello");
        String d = c.intern();

        System.out.println(a == b);        // true  — same pool object
        System.out.println(a == c);        // false — c is a heap object
        System.out.println(a.equals(c));   // true  — same content
        System.out.println(a == d);        // true  — d is the interned pool object

        // Always use equals() to compare string content
        // == compares references, not content
    }
}
```

### Common Operations

```java
package com.example.strings;

public class StringOperationsDemo {
    public static void main(String[] args) {

        String s = "  Hello, World!  ";

        // Java 11+ methods
        System.out.println(s.strip());           // "Hello, World!" — Unicode-aware trim
        System.out.println(s.stripLeading());    // "Hello, World!  "
        System.out.println(s.stripTrailing());   // "  Hello, World!"
        System.out.println("".isBlank());        // true — also true for whitespace-only
        System.out.println("  ".isBlank());      // true
        System.out.println("hello\nworld".lines().count()); // 2 — splits on line terminators
        System.out.println("ab".repeat(3));      // "ababab"

        // Core methods
        String base = "Hello, World!";
        System.out.println(base.substring(7, 12));         // "World"
        System.out.println(base.indexOf("World"));         // 7
        System.out.println(base.replace("World", "Java")); // "Hello, Java!"
        System.out.println(base.toLowerCase());            // "hello, world!"
        System.out.println(base.startsWith("Hello"));      // true
        System.out.println(base.contains("World"));        // true

        // Splitting
        String csv = "a,b,c,d";
        String[] parts = csv.split(",");
        System.out.println(parts.length);  // 4

        // Joining (Java 8+)
        String joined = String.join("-", "2024", "01", "15");
        System.out.println(joined);  // "2024-01-15"

        // Formatted (Java 15+, replaces String.format)
        String formatted = "User: %s, Age: %d".formatted("Alice", 30);
        System.out.println(formatted);  // "User: Alice, Age: 30"
    }
}
```

### StringBuilder for Dynamic Strings

```java
package com.example.strings;

public class StringBuilderDemo {
    public static void main(String[] args) {

        StringBuilder sb = new StringBuilder(256);  // initial capacity hint

        sb.append("SELECT ");
        sb.append("id, name, email ");
        sb.append("FROM users ");
        sb.append("WHERE active = true");

        // Chaining
        String query = new StringBuilder()
                .append("INSERT INTO orders (user_id, total) ")
                .append("VALUES (?, ?)")
                .toString();

        System.out.println(query);

        // Insert and delete
        StringBuilder s = new StringBuilder("Hello World");
        s.insert(5, ",");        // "Hello, World"
        s.delete(0, 6);          // "World"
        s.reverse();             // "dlroW"
        System.out.println(s);   // "dlroW"
    }
}
```

### Text Blocks (Java 15+)

```java
package com.example.strings;

public class TextBlockDemo {
    public static void main(String[] args) {

        // Multi-line string without escape sequences
        String json = """
                {
                    "name": "Alice",
                    "age": 30
                }
                """;

        String sql = """
                SELECT u.id, u.name, o.total
                FROM users u
                JOIN orders o ON o.user_id = u.id
                WHERE u.active = true
                ORDER BY o.created_at DESC
                """;

        System.out.println(json);
        System.out.println(sql);
    }
}
```

---

## 5. Engineering Decisions

**Use `String` when:**
- The string is a parameter, return value, field, or constant.
- String content does not change after creation.

**Use `StringBuilder` when:**
- Building a string piece-by-piece in a loop or method chain.
- Constructing SQL fragments, file content, or log messages programmatically.

**Use `String.format()` / `.formatted()` when:**
- Producing human-readable output with mixed types (numbers, dates).
- For high-throughput paths, avoid — it uses `java.util.Formatter` which has overhead.

**Never use `StringBuffer` unless:**
- You are maintaining legacy code that is already using it.
- In all new code, `StringBuilder` with proper synchronization at a higher level is correct.

---

## 6. Common Problems

**NullPointerException on string comparison:**
```java
// BAD: if status is null, this throws NPE
if (status.equals("ACTIVE")) { ... }

// GOOD: use the constant on the left
if ("ACTIVE".equals(status)) { ... }

// Or use Objects.equals for null safety
if (Objects.equals(status, "ACTIVE")) { ... }
```

**Using == instead of equals():**
```java
// Works by coincidence for string literals (pool), fails for constructed strings
String input = request.getParameter("action");
if (input == "submit") { ... }  // WRONG — always false for HTTP parameters
if (input.equals("submit")) { ... }  // CORRECT
```

**Unnecessary toString() on a String:**
```java
String name = someObject.getName().toString();  // getName() already returns String
// Minor inefficiency, but signals lack of understanding
```

**Concatenating inside log statements:**
```java
// BAD: allocates the concatenated string even if DEBUG is disabled
logger.debug("Processing user: " + user.getId() + " at " + now);

// GOOD: parameterized logging — string is built only if the level is enabled
logger.debug("Processing user: {} at {}", user.getId(), now);
```

---

## 7. Production Perspective

- **Log message strings**: Always use parameterized logging (SLF4J `{}` placeholders). Never concatenate in log arguments.
- **SQL building**: Never concatenate user input into SQL strings. Use `PreparedStatement` or JPA named parameters. `StringBuilder` for dynamic SQL clauses (like WHERE conditions) is acceptable, but always with parameter binding.
- **Large string processing**: For reading large files, use `BufferedReader.lines()` or `Files.lines()` — these are lazy streams and do not load the entire file into memory.
- **Interning**: `String.intern()` is rarely needed in application code. It can backfire — the pool has limited capacity in older JVMs, and mass interning causes GC pressure in the pool space.

---

## 8. Related Topics

- [java-fundamentals.md](java-fundamentals.md) — Immutability relates to `final` fields and pass-by-value
- [memory-and-references.md](memory-and-references.md) — String pool lives on the heap
- [io-and-nio.md](io-and-nio.md) — Reading and writing strings from files
- [Module 03 — Functional Java](../03-functional-java/README.md) — `String.lines()`, stream of strings

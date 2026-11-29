# Java 13 — September 2019

Continued refinement of Switch Expressions (preview) and introduced Text Blocks as a preview feature.

---

## Language Features (Preview)

### Switch Expressions — yield Keyword

**Introduced:** Java 13 | **Status:** Preview 2 → Final in Java 14

- **What:** Added the `yield` keyword for multi-statement cases in switch expressions.
- **Why:** Arrow (`->`) cases can only have a single expression. For multi-line logic, `yield` returns the value from a colon-case block.

```java
int numLetters = switch (day) {
    case MONDAY, FRIDAY, SUNDAY -> 6;
    case TUESDAY -> 7;
    case THURSDAY, SATURDAY -> {
        // Multi-statement block — use yield to return a value
        System.out.println("Computing for: " + day);
        yield 8;
    }
    default -> {
        int len = day.toString().length();
        yield len;
    }
};
```

**Revision point:** `yield` is only valid inside a switch expression block (colon-case or arrow with braces). It is a context-sensitive keyword — `int yield = 5;` is still valid as a variable name.

---

### Text Blocks

**Introduced:** Java 13 | **Status:** Preview → Final in Java 15

- **What:** Multi-line string literals delimited by `"""`. Automatic stripping of incidental whitespace.
- **Why:** Embedding SQL, JSON, HTML, XML in code as string literals was ugly with `\n` and `\`.

```java
// Java 12 and before — ugly multi-line strings
String json = "{\n" +
              "    \"name\": \"Alice\",\n" +
              "    \"age\": 30\n" +
              "}";

// Java 13 Text Block (preview)
String json = """
        {
            "name": "Alice",
            "age": 30
        }
        """;

// SQL example
String query = """
        SELECT u.id, u.name, o.total
        FROM users u
        JOIN orders o ON o.user_id = u.id
        WHERE u.active = true
        ORDER BY o.created_at DESC
        """;

// HTML
String html = """
        <html>
            <body>
                <h1>Hello</h1>
            </body>
        </html>
        """;
```

**Revision point:** The indentation of the closing `"""` determines the base indentation to strip. Content to the right of the closing `"""` position is preserved. Trailing `"""` on its own line adds a newline at the end.

**Incidental whitespace:** Java automatically strips leading whitespace that is common to all lines (determined by the closing `"""`).

---

### Text Block Escape Sequences (Preview 2)

**Introduced:** Java 14 (refinement) | **Status:** See Java 14

Two additional escape sequences were added in Java 14's preview:
- `\<line-terminator>` — suppress newline (join lines)
- `\s` — explicit space (prevents trailing space removal)

---

## Socket API Reimplemented

### Reimplemented Legacy Socket API

**Introduced:** Java 13 | **Status:** Final (JEP 353)

- **What:** `java.net.Socket` and `java.net.ServerSocket` reimplemented using NIO.
- **Why:** The old implementation used native code and had issues with virtual threads and Project Loom (virtual threads cannot park native code efficiently).
- **Example:** No code change — fully transparent to developers. Required for virtual threads (Java 21).

**Revision point:** This was groundwork for Project Loom. Without this, virtual threads could not efficiently block on socket I/O.

---

## JVM Features

### Dynamic CDS Archives

**Introduced:** Java 13 | **Status:** Final (JEP 350)

- **What:** Automatically create a Class-Data Sharing (CDS) archive at application shutdown.
- **Why:** Java 10's AppCDS required manual two-step archive creation. Dynamic CDS automates it.

```bash
# Run once — archive is created at shutdown
java -XX:ArchiveClassesAtExit=app.jsa -cp app.jar com.example.Main

# Subsequent runs use the archive — faster startup
java -XX:SharedArchiveFile=app.jsa -cp app.jar com.example.Main
```

---

### ZGC: Uncommit Unused Memory

**Introduced:** Java 13 | **Status:** Final (JEP 351)

- **What:** ZGC now returns uncommitted heap memory to the OS when it is no longer needed.
- **Why:** Important for containers and cloud deployments where memory cost is proportional to usage.

```bash
java -XX:+UseZGC -XX:ZUncommitDelay=300 MyApp  # uncommit after 300s of inactivity
```

---

## Deprecated

| Item | Notes |
|------|-------|
| `java.lang.Runtime.traceInstructions()` | No-op since long ago; formally deprecated |
| `java.lang.Runtime.traceMethodCalls()` | No-op; formally deprecated |

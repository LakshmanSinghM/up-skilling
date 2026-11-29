# Java 18 — March 2022

UTF-8 as the default charset. Simple Web Server. Finalization deprecated. Pattern matching for switch continued as preview.

---

## Charset

### UTF-8 by Default

**Introduced:** Java 18 | **Status:** Final (JEP 400)

- **What:** UTF-8 is now the default charset for all Java APIs that depend on the platform default charset (`Charset.defaultCharset()`).
- **Why:** Previously, the default charset depended on the OS locale — different on Windows (Cp1252/GBK), Linux (UTF-8), causing platform-specific bugs with file I/O, `System.out`, and network streams.

```java
// Before Java 18 — could be Cp1252 on Windows
System.out.println(Charset.defaultCharset());  // UTF-8 on Java 18+

// APIs that use the default charset (now always UTF-8):
new FileReader("file.txt");          // UTF-8
new InputStreamReader(stream);       // UTF-8
new PrintStream(System.out);         // UTF-8

// To use old behavior (platform encoding), use explicit charset:
new FileReader("file.txt", Charset.forName(System.getProperty("native.encoding")));
```

**Revision point:** This can be a breaking change if your code relied on the platform charset (e.g., Windows server reading files encoded in Windows-1252). Audit code using `FileReader`, `FileWriter`, `InputStreamReader`, `OutputStreamWriter` without explicit charset.

---

## Developer Tools

### Simple Web Server

**Introduced:** Java 18 | **Status:** Final (JEP 408)

- **What:** A minimal HTTP file server launched from the command line or programmatically.
- **Why:** Quick way to serve static files for testing, prototyping, or documentation.

```bash
# Command line — serve current directory on port 8000
jwebserver

# Custom port and directory
jwebserver -p 9090 -d /path/to/files

# Bind to specific address
jwebserver -b 0.0.0.0 -p 8080
```

```java
// Programmatic API
var server = SimpleFileServer.createFileServer(
        new InetSocketAddress(8080),
        Path.of("/data/static"),
        SimpleFileServer.OutputLevel.INFO
);
server.start();
```

---

### Code Snippets in Javadoc

**Introduced:** Java 18 | **Status:** Final (JEP 413)

- **What:** `@snippet` tag in Javadoc for embedding validated, highlighted code examples.
- **Why:** Old `@code` and `<pre>` blocks have no IDE support, no highlighting, no validation.

```java
/**
 * Usage example:
 * {@snippet :
 *   var user = new User(1L, "Alice");
 *   System.out.println(user.name()); // @highlight substring="name"
 * }
 */
public record User(Long id, String name) {}
```

---

## Reflection

### Reimplement Core Reflection with Method Handles

**Introduced:** Java 18 | **Status:** Final (JEP 416)

- **What:** `java.lang.reflect.Method`, `Field`, `Constructor` now use method handles internally instead of bytecode generation.
- **Why:** Reduces maintenance burden, improves performance consistency, and aligns with VarHandles/MethodHandles.
- **Example:** No code change — fully transparent to developers. Reflection behavior is unchanged.

---

## Language — Preview

### Pattern Matching for switch — Preview 2

**Introduced:** Java 17 (preview) | **Status:** Preview 2 in Java 18 (JEP 420)

Refinements to guarded patterns:

```java
// Java 18: "when" guards on cases (syntax finalized in Java 21)
// In Java 18 preview, used &&:
Object obj = getObj();
String result = switch (obj) {
    case Integer i && i > 0 -> "positive int: " + i;
    case Integer i           -> "non-positive int: " + i;
    case String s && !s.isEmpty() -> "non-empty string: " + s;
    default -> "other";
};
```

---

### Internet-Address Resolution SPI

**Introduced:** Java 18 | **Status:** Final (JEP 418)

- **What:** `InetAddress` lookup can now use a pluggable SPI instead of the OS resolver.
- **Why:** Enables custom DNS resolution — useful for testing, containers, and service meshes.

```java
// Custom resolver (implement InetAddressResolverProvider)
// Useful for unit testing DNS-dependent code without actual DNS
```

---

## Deprecations

### Finalization Deprecated for Removal

**Introduced:** Java 18 | **Status:** Deprecated for removal (JEP 421)

- **What:** `Object.finalize()` and `Finalizer` are deprecated for removal.
- **Why:** Finalizers are unpredictable, slow GC, and can cause resource leaks and resurrection of objects.

**Replacement:** Use `Cleaner` (Java 9+) or `AutoCloseable` with try-with-resources.

```java
// Before — using finalize (DO NOT USE)
@Override
protected void finalize() {
    closeResource();  // unpredictable timing, may never run
}

// Correct: AutoCloseable
class Resource implements AutoCloseable {
    @Override
    public void close() { closeNativeHandle(); }
}
try (var r = new Resource()) { ... }

// Or: Cleaner for non-AutoCloseable resources
class ManagedResource {
    private static final Cleaner cleaner = Cleaner.create();
    private final Cleaner.Cleanable cleanable;

    ManagedResource() {
        cleanable = cleaner.register(this, new CleanAction(nativeHandle));
    }

    static class CleanAction implements Runnable {
        long nativeHandle;
        CleanAction(long h) { nativeHandle = h; }
        @Override public void run() { releaseNative(nativeHandle); }
    }
}
```

**Revision point:** Any class overriding `finalize()` should be refactored before Java 24 (when it becomes a no-op). Check dependencies for finalizer usage with `jdeprscan`.

---

## Foreign API

### Foreign Function & Memory API — Second Incubator

**Introduced:** Java 17 (1st incubator) | **Status:** Second Incubator in Java 18 (JEP 419)

> See Java 22 for the final, stable FFM API.

---

## JVM

### Vector API — Third Incubator

**Introduced:** Java 16 | **Status:** Third Incubator in Java 18 (JEP 417)

> API continues to stabilize. Still incubating through Java 24.

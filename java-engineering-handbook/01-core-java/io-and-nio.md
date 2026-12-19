# I/O and NIO

## 1. Overview

Java has two I/O frameworks: the original `java.io` (stream-based, blocking) and `java.nio` / `java.nio.file` (buffer-based, with optional non-blocking channels). For most backend file operations, `java.nio.file.Files` and `Path` are the right choice. For high-performance network I/O, NIO channels and selectors are relevant — though most Java backend developers work through frameworks (Netty, Spring WebFlux) that abstract this.

---

## 2. Why It Matters

Serialization is a source of security vulnerabilities and silent compatibility breaks. File I/O without buffering is orders of magnitude slower than buffered I/O. Understanding `Path` vs `File`, and when to use streams vs channel APIs, prevents common bugs with large file processing.

---

## 3. Internal Working

### java.io: Stream Model

`java.io` is built on the decorator pattern. Streams can be wrapped to add capabilities:
```
FileInputStream → BufferedInputStream → DataInputStream → ...
```
Each wrapper delegates to the next, adding functionality (buffering, data-type parsing). **Always wrap `FileInputStream`/`FileOutputStream` with a `BufferedInputStream`/`BufferedOutputStream`** — unbuffered streams make one syscall per byte.

### java.nio.file: Path and Files

`java.nio.file.Path` is the modern replacement for `java.io.File`. `Files` provides factory methods for common operations. `Path` does not perform I/O — it is just a path representation. Operations are performed via `Files.*` static methods.

### Channels and ByteBuffer

NIO channels (`FileChannel`, `SocketChannel`) operate on `ByteBuffer` objects. A `ByteBuffer` has a `position`, `limit`, and `capacity`. After writing to it, call `flip()` before reading. After reading, call `clear()` or `compact()` before writing again. Getting this wrong (forgetting `flip()`) is the most common NIO bug.

### Serialization

Java serialization (`Serializable`) converts an object graph to a byte stream. It is controlled by `serialVersionUID`. Security warning: Java deserialization of untrusted data is a critical vulnerability — attackers can execute arbitrary code via crafted serialized payloads.

---

## 4. Code Implementation

### Reading and Writing Files (NIO.2)

```java
package com.example.io;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.*;
import java.util.List;
import java.util.stream.Stream;

public class FilesApiDemo {
    public static void main(String[] args) throws IOException {

        Path path = Path.of("data", "config.json");

        // --- Writing ---
        // Write a string (creates file, truncates if exists)
        Files.writeString(path, "{\"env\": \"prod\"}", StandardCharsets.UTF_8);

        // Write bytes
        byte[] bytes = "binary data".getBytes(StandardCharsets.UTF_8);
        Files.write(path, bytes);

        // Append to file
        Files.writeString(path, "\nmore data", StandardOpenOption.APPEND,
                StandardOpenOption.CREATE);

        // Write a list of lines
        Files.write(path, List.of("line1", "line2", "line3"), StandardCharsets.UTF_8);

        // --- Reading ---
        // Read entire file as String
        String content = Files.readString(path, StandardCharsets.UTF_8);

        // Read all lines into List (loads entire file into memory)
        List<String> lines = Files.readAllLines(path, StandardCharsets.UTF_8);

        // Read lines lazily as Stream (file handle open until stream closes)
        try (Stream<String> stream = Files.lines(path, StandardCharsets.UTF_8)) {
            stream.filter(l -> !l.isBlank())
                  .forEach(System.out::println);
        }

        // Read bytes
        byte[] data = Files.readAllBytes(path);

        // --- File Operations ---
        Files.copy(Path.of("source.txt"), Path.of("dest.txt"),
                StandardCopyOption.REPLACE_EXISTING);
        Files.move(Path.of("old.txt"), Path.of("new.txt"),
                StandardCopyOption.ATOMIC_MOVE);
        Files.delete(path);
        Files.deleteIfExists(path);

        // Create directories (including parents)
        Files.createDirectories(Path.of("logs/2024/01"));

        // Check existence and properties
        System.out.println(Files.exists(path));
        System.out.println(Files.isDirectory(path));
        System.out.println(Files.size(path));
    }
}
```

### Walking Directory Trees

```java
package com.example.io;

import java.io.IOException;
import java.nio.file.*;
import java.util.List;
import java.util.stream.Stream;

public class DirectoryWalkDemo {
    public static void main(String[] args) throws IOException {

        Path root = Path.of("/data/logs");

        // Walk directory tree lazily — always use try-with-resources
        try (Stream<Path> paths = Files.walk(root)) {
            List<Path> logFiles = paths
                    .filter(Files::isRegularFile)
                    .filter(p -> p.toString().endsWith(".log"))
                    .toList();
        }

        // List only immediate children
        try (Stream<Path> entries = Files.list(root)) {
            entries.forEach(System.out::println);
        }

        // Find with glob pattern
        try (Stream<Path> found = Files.find(root, Integer.MAX_VALUE,
                (p, attr) -> attr.isRegularFile() && p.toString().contains("error"))) {
            found.forEach(System.out::println);
        }

        // Walk file tree with visitor (more control)
        Files.walkFileTree(root, new SimpleFileVisitor<>() {
            @Override
            public FileVisitResult visitFile(Path file, java.nio.file.attribute.BasicFileAttributes attrs) {
                System.out.println("File: " + file);
                return FileVisitResult.CONTINUE;
            }

            @Override
            public FileVisitResult visitFileFailed(Path file, IOException exc) {
                System.err.println("Failed: " + file + " — " + exc.getMessage());
                return FileVisitResult.CONTINUE;  // skip and continue
            }
        });
    }
}
```

### Buffered java.io for Large Files

```java
package com.example.io;

import java.io.*;
import java.nio.charset.StandardCharsets;

public class BufferedIODemo {
    public static void main(String[] args) throws IOException {

        // Always buffer — without BufferedReader, one syscall per char
        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(new FileInputStream("large.csv"), StandardCharsets.UTF_8))) {

            String line;
            while ((line = reader.readLine()) != null) {
                // process line
            }
        }

        // Write with buffering
        try (BufferedWriter writer = new BufferedWriter(
                new OutputStreamWriter(new FileOutputStream("output.txt"), StandardCharsets.UTF_8))) {

            writer.write("header line");
            writer.newLine();
            for (int i = 0; i < 100_000; i++) {
                writer.write("row " + i);
                writer.newLine();
            }
        }  // flush and close
    }
}
```

### NIO Channels and ByteBuffer

```java
package com.example.io;

import java.io.*;
import java.nio.*;
import java.nio.channels.*;
import java.nio.file.*;

public class FileChannelDemo {
    public static void main(String[] args) throws IOException {

        // FileChannel for large file copy (zero-copy when possible)
        try (FileChannel src  = FileChannel.open(Path.of("source.bin"), StandardOpenOption.READ);
             FileChannel dest = FileChannel.open(Path.of("dest.bin"),
                     StandardOpenOption.WRITE, StandardOpenOption.CREATE)) {

            src.transferTo(0, src.size(), dest);  // OS-level zero-copy (sendfile)
        }

        // Memory-mapped file — large file read with random access
        try (FileChannel channel = FileChannel.open(Path.of("large.dat"), StandardOpenOption.READ)) {
            MappedByteBuffer buffer = channel.map(
                    FileChannel.MapMode.READ_ONLY, 0, channel.size());

            // Read directly — no copy to heap
            while (buffer.hasRemaining()) {
                byte b = buffer.get();
                // process byte
            }
        }

        // ByteBuffer read/write pattern
        ByteBuffer buf = ByteBuffer.allocate(4096);
        try (ReadableByteChannel channel = Channels.newChannel(System.in)) {
            while (channel.read(buf) != -1) {
                buf.flip();       // switch from write mode to read mode
                while (buf.hasRemaining()) {
                    buf.get();    // consume bytes
                }
                buf.clear();      // switch back to write mode
            }
        }
    }
}
```

### Serialization

```java
package com.example.io;

import java.io.*;

// MUST implement Serializable to be serialized
public class UserSession implements Serializable {

    // Explicit serialVersionUID — required for compatibility
    // If the class changes and serialVersionUID stays the same, old data can be loaded
    // If you change the class and DON'T declare this, the JVM generates one from the class structure
    // — any change to the class will make old serialized data incompatible
    @Serial
    private static final long serialVersionUID = 1L;

    private final String userId;
    private final String token;

    // transient fields are NOT serialized
    transient private String cachedData;

    // static fields are NOT serialized (class-level, not instance-level)
    private static int sessionCount = 0;

    public UserSession(String userId, String token) {
        this.userId = userId;
        this.token = token;
    }

    public static void main(String[] args) throws IOException, ClassNotFoundException {

        UserSession session = new UserSession("user-123", "jwt-token-abc");

        // Serialize
        try (ObjectOutputStream oos = new ObjectOutputStream(
                new BufferedOutputStream(new FileOutputStream("session.ser")))) {
            oos.writeObject(session);
        }

        // Deserialize
        try (ObjectInputStream ois = new ObjectInputStream(
                new BufferedInputStream(new FileInputStream("session.ser")))) {
            UserSession loaded = (UserSession) ois.readObject();
            System.out.println(loaded.userId);  // "user-123"
        }
    }
}
```

---

## 5. Engineering Decisions

**`Path` / `Files` vs `java.io.File`:**
- Always use `Path` and `Files` in new code. `java.io.File` is legacy.
- `File.exists()` is not atomic — the file can disappear between the check and the use. Use `Files.exists()` with appropriate error handling, or just try the operation and catch `NoSuchFileException`.

**When to use `Files.lines()` vs `Files.readAllLines()`:**
- `Files.readAllLines()`: reads entire file into memory. Only for small files.
- `Files.lines()`: lazy stream, one line in memory at a time. Required for large files. **Must** use try-with-resources.

**When to use `FileChannel`:**
- Large file copies: `transferTo()` uses OS zero-copy (Linux `sendfile`).
- Memory-mapped files: random access to large binary files without reading into the JVM heap.
- For normal application file I/O, `Files.readString()` / `Files.writeString()` or buffered streams are simpler.

**Serialization alternatives:**
- Never use Java serialization for untrusted input — deserializing malicious data can execute arbitrary code.
- For persistence: use JSON (Jackson), Protobuf, Avro, or database-backed storage instead.
- For caching (Redis): use JSON or Kryo.
- If you must use Java serialization, use `ObjectInputFilter` to whitelist allowed classes.

---

## 6. Common Problems

**Forgetting to close streams — resource leak:**
```java
// WRONG: stream not closed if processLine() throws
BufferedReader reader = new BufferedReader(new FileReader("file.txt"));
// exception thrown here → reader never closed

// CORRECT: try-with-resources
try (BufferedReader reader = new BufferedReader(new FileReader("file.txt"))) {
    // ...
}
```

**Reading large files entirely into memory:**
```java
// BAD for a 2GB file
byte[] all = Files.readAllBytes(Path.of("large.bin"));  // OutOfMemoryError

// GOOD: stream it
try (InputStream in = Files.newInputStream(Path.of("large.bin"))) {
    byte[] buf = new byte[8192];
    int read;
    while ((read = in.read(buf)) != -1) { process(buf, read); }
}
```

**NIO ByteBuffer — forgetting flip():**
```java
ByteBuffer buf = ByteBuffer.allocate(1024);
channel.read(buf);     // writes into buffer (position advances)
// buf.flip();         // FORGOT THIS — position stays at end, nothing to read!
while (buf.hasRemaining()) { process(buf.get()); }  // reads nothing
```

**Hardcoded platform-specific path separators:**
```java
// WRONG on Windows
String path = "/data/files/" + filename;

// CORRECT — use Path.of() with multiple segments
Path path = Path.of("data", "files", filename);
// Or use File.separator explicitly for string paths
```

---

## 7. Production Perspective

- **Spring's `Resource` abstraction** (`ClassPathResource`, `FileSystemResource`, `UrlResource`) wraps `java.io` and `java.nio` with a uniform API. Use it in Spring applications instead of raw `Path`/`Files` for testability and classpath resource loading.
- **Large log file processing**: use `Files.lines()` with a stream pipeline — load one line at a time, filter and aggregate without loading gigabytes into memory.
- **File upload handling in Spring Boot**: use `MultipartFile.transferTo(Path)` for saving uploads. Never store uploaded file content in a `byte[]` — it goes into heap memory and can cause OOM for large files.
- **Temp files**: use `Files.createTempFile()` and delete with a shutdown hook or try-with-resources on a custom `AutoCloseable` wrapper. Never hardcode temp paths.

---

## 8. Related Topics

- [exception-handling.md](exception-handling.md) — `IOException` and try-with-resources
- [memory-and-references.md](memory-and-references.md) — Off-heap memory via `ByteBuffer.allocateDirect()`
- [Module 04 — Concurrency](../04-concurrency/README.md) — `AsynchronousFileChannel` for async I/O
- [Module 09 — Spring Integration](../09-spring-integration/README.md) — Spring's `Resource` abstraction

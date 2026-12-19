# Java 9 to 11 Features (LTS)

## 1. Overview
Java 9–11 reshaped the JDK internals with JPMS modularity (Java 9), `var` local type inference & AppCDS (Java 10), and finalized `java.net.http.HttpClient`, modern `String`/`Files` helpers, and open-sourced Java Flight Recorder in **Java 11 LTS** (September 2018).

## 2. Why It Matters
Upgrading from Java 8 to 11 encounters three major ecosystem changes: G1 becomes the default GC, Java EE/CORBA modules (`javax.xml.bind`) are removed, and Compact Strings halve ASCII heap footprint.

## 3. Internal Working
- **Compact Strings (Java 9):** `String` switches from `char[]` (2 bytes/char) to `byte[]` + 1-byte coder flag (Latin-1 vs UTF-16), cutting string RAM by up to 50%.
- **Nest-Based Access Control (Java 11):** Eliminates synthetic bridge methods (`access$000`) between outer and inner classes.
- **Unified JVM Logging (`-Xlog`):** Replaces `-XX:+PrintGCDetails` with `-Xlog:gc*`.

## 4. Code Implementation
```java
package com.example.versions;

import java.net.URI;
import java.net.http.*;
import java.time.Duration;
import java.util.*;
import java.util.function.Predicate;

public class Java11FeaturesDemo {
    public static void main(String[] args) {
        // Java 9 immutable factories + Java 10 var
        var roles = List.of("ADMIN", "USER");
        var copy  = Map.copyOf(Map.of("env", "prod"));

        // Java 11 String + Predicate.not
        var lines = " alpha \n \n beta ".lines()
                .map(String::strip)
                .filter(Predicate.not(String::isBlank))
                .toList(); // Java 16+ (or Collectors.toList() on 11)
        System.out.println(lines + " " + roles + " " + copy);

        // Java 11 Standard HttpClient (reusable, thread-safe, HTTP/2)
        var client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
        var req = HttpRequest.newBuilder(URI.create("https://example.com")).GET().build();
        System.out.println("Prepared request: " + req.uri() + " via " + client.version());
    }
}
```

## 5. Engineering Decisions
- Reuse a single `HttpClient` bean across the application (do not instantiate one per HTTP call, or you leak connection pools/threads).
- Use `String.strip()` instead of `String.trim()` for full Unicode whitespace handling.

## 6. Common Problems
- Missing `jakarta.xml.bind-api` / `javax.annotation-api` dependencies after leaving Java 8 (removed in Java 11 via JEP 320).
- Old `-XX:+PrintGCDetails` flags crashing Java 11+ startups—migrate to `-Xlog:gc*`.

## 7. Production Perspective
- Java 11 is supported by Spring Boot 2.x; Spring Boot 3.x requires Java 17+.

## 8. Related Topics
- [java-12-to-16-features.md](java-12-to-16-features.md)
- [VERSION-MATRIX.md](../VERSION-MATRIX.md)

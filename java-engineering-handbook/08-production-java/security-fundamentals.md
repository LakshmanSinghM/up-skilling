# Security Fundamentals in Production Java

## 1. Overview
Backend Java security requires strict **input validation**, **parameterized queries** (zero SQL concatenation), **safe XML/JSON parsing**, avoiding native **Java deserialization**, secure secret handling, and automated dependency CVE scanning.

## 2. Why It Matters
A single unsafe `ObjectInputStream.readObject()`, XXE-enabled XML parser, or concatenated SQL string gives attackers full remote code execution (RCE) or complete database exfiltration.

## 3. Internal Working
- **Deserialization RCE:** `ObjectInputStream` instantiates arbitrary classpath gadget classes before type casting. Never call `readObject()` on untrusted bytes; use JSON/Protobuf or enforce strict `ObjectInputFilter` allowlists.
- **XXE (XML External Entity) Injection:** Default `DocumentBuilderFactory` / `SAXParserFactory` may resolve external `file://` or `http://` DTD entities unless explicitly disabled (`disallow-doctype-decl`).
- **SQL Injection:** `PreparedStatement` / JPA `:namedParam` binds parameters out-of-band as typed values, never parsed as SQL syntax.

## 4. Code Implementation
```java
package com.example.production;

import javax.xml.XMLConstants;
import javax.xml.parsers.DocumentBuilderFactory;
import javax.xml.parsers.ParserConfigurationException;
import java.security.MessageDigest;
import java.nio.charset.StandardCharsets;

public class SecurityBasicsDemo {

    // Constant-time comparison prevents timing side-channel attacks on HMAC/API keys
    public static boolean constantTimeEquals(String a, String b) {
        return MessageDigest.isEqual(
            a.getBytes(StandardCharsets.UTF_8),
            b.getBytes(StandardCharsets.UTF_8)
        );
    }

    // XXE-hardened XML parser configuration
    public static DocumentBuilderFactory safeXmlFactory() throws ParserConfigurationException {
        DocumentBuilderFactory dbf = DocumentBuilderFactory.newInstance();
        dbf.setFeature(XMLConstants.FEATURE_SECURE_PROCESSING, true);
        dbf.setFeature("http://apache.org/xml/features/disallow-doctype-decl", true);
        dbf.setXIncludeAware(false);
        dbf.setExpandEntityReferences(false);
        return dbf;
    }
}
```

## 5. Engineering Decisions
- Enforce Bean Validation (`@Valid`, `@NotBlank`, `@Size`, `@Pattern`) on every REST DTO boundary.
- Run OWASP Dependency-Check / Trivy / GitHub Dependabot in CI on every PR to catch CVEs (e.g., Log4Shell, Jackson polymorphic typing).

## 6. Common Problems
- Enabling `objectMapper.enableDefaultTyping()` (Jackson polymorphic deserialization) on untrusted JSON payloads—creates deserialization gadget RCE vulnerabilities.
- Comparing HMAC signatures or webhook secrets using `String.equals()` instead of `MessageDigest.isEqual()`.
- Trusting user-supplied URLs in `RestTemplate`/`HttpClient` without IP allowlisting (SSRF against AWS IMDS `169.254.169.254`).

## 7. Production Perspective
- Run containers as non-root (`USER 10001`), mount root filesystem read-only where possible, and restrict Spring Boot Actuator endpoints behind internal network/auth policies.

## 8. Related Topics
- [Module 01 — I/O and NIO](../01-core-java/io-and-nio.md) (Serialization dangers)
- [Module 09 — Spring Security Internals](../09-spring-integration/spring-security-internals.md)

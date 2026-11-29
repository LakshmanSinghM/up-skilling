# Exception Handling

## 1. Overview

Java exceptions form a hierarchy rooted at `Throwable`. Checked exceptions require explicit handling; unchecked exceptions do not. `try-with-resources` is the standard for resource management. Production exception handling requires wrapping, cause chaining, and custom exception types — not catching and swallowing.

---

## 2. Why It Matters

Exception swallowing is the number one source of silent production failures. Incorrect checked vs unchecked usage clutters APIs and forces callers to handle errors they cannot recover from. `finally` without try-with-resources can hide the original exception.

---

## 3. Internal Working

### Hierarchy

```
Throwable
├── Error                    ← JVM-level, unrecoverable: OutOfMemoryError, StackOverflowError
└── Exception
    ├── RuntimeException     ← Unchecked: NullPointerException, IllegalArgumentException
    └── (other)              ← Checked: IOException, SQLException
```

**Checked exceptions**: the compiler enforces that callers either catch them or declare them with `throws`. Signals recoverable conditions the caller should handle.

**Unchecked exceptions** (`RuntimeException` and its subclasses): no compiler enforcement. Signal programming errors (null dereference, out of bounds, illegal state) that callers typically cannot meaningfully recover from.

**Errors**: serious JVM failures. Never catch `Error` unless you are writing framework-level infrastructure with a specific recovery strategy.

### try-with-resources (Java 7+)

Any class implementing `AutoCloseable` can be used in a try-with-resources statement. The resource's `close()` is called automatically in a `finally`-equivalent block, in the reverse order of declaration, even if the body or other resources throw exceptions.

If both the body and `close()` throw exceptions, the `close()` exception is **suppressed** (attached to the primary exception). Retrieve suppressed exceptions with `ex.getSuppressed()`. This avoids the "lost exception" problem of manual `finally`.

---

## 4. Code Implementation

### Checked vs Unchecked Design

```java
package com.example.exceptions;

import java.io.IOException;

// Custom checked exception — caller MUST handle or declare
public class PaymentGatewayException extends Exception {

    private final String errorCode;

    public PaymentGatewayException(String message, String errorCode) {
        super(message);
        this.errorCode = errorCode;
    }

    // Wrapping a cause — always preserve the original exception
    public PaymentGatewayException(String message, String errorCode, Throwable cause) {
        super(message, cause);
        this.errorCode = errorCode;
    }

    public String getErrorCode() { return errorCode; }
}

// Custom unchecked exception — for programming errors or domain rule violations
public class InsufficientFundsException extends RuntimeException {

    private final long availableBalance;
    private final long requiredAmount;

    public InsufficientFundsException(long available, long required) {
        super("Insufficient funds: available=" + available + ", required=" + required);
        this.availableBalance = available;
        this.requiredAmount = required;
    }

    public long getAvailableBalance() { return availableBalance; }
    public long getRequiredAmount()   { return requiredAmount; }
}
```

### Try-with-Resources

```java
package com.example.exceptions;

import java.io.*;
import java.nio.file.*;
import java.sql.*;

public class ResourceManagementDemo {

    // Multiple resources: closed in reverse order (reader first, then connection)
    public String readFromDatabase(String query, Connection connection) throws SQLException {
        // Resources declared in the try — both are auto-closed
        try (PreparedStatement stmt = connection.prepareStatement(query);
             ResultSet rs = stmt.executeQuery()) {

            if (rs.next()) {
                return rs.getString(1);
            }
            return null;

        }  // stmt.close() then connection is managed by the caller
        // If both rs processing AND rs.close() throw, the close exception is suppressed
    }

    // Implementing AutoCloseable for custom resources
    public static class DatabaseConnection implements AutoCloseable {

        private final String url;

        public DatabaseConnection(String url) {
            this.url = url;
            System.out.println("Connected to: " + url);
        }

        public void query(String sql) {
            System.out.println("Executing: " + sql);
        }

        @Override
        public void close() {
            System.out.println("Connection closed: " + url);
        }
    }

    public static void main(String[] args) {
        try (DatabaseConnection conn = new DatabaseConnection("jdbc:postgresql://localhost/app")) {
            conn.query("SELECT 1");
        }  // close() called here automatically
        // Output:
        // Connected to: jdbc:postgresql://localhost/app
        // Executing: SELECT 1
        // Connection closed: jdbc:postgresql://localhost/app
    }
}
```

### Multi-Catch and Exception Chaining

```java
package com.example.exceptions;

import java.io.*;
import java.sql.*;

public class ExceptionChainingDemo {

    public void processUserData(long userId) {
        try {
            String data = loadFromFile(userId);
            saveToDatabase(data);

        // Multi-catch: handles multiple exception types with one block
        // Only when the same handling logic applies to all
        } catch (IOException | SQLException ex) {
            // Always wrap with cause, never just log and swallow
            throw new DataProcessingException("Failed to process user " + userId, ex);
        }
    }

    private String loadFromFile(long userId) throws IOException {
        // simulated
        return "data";
    }

    private void saveToDatabase(String data) throws SQLException {
        // simulated
    }

    // Custom exception that wraps the cause
    static class DataProcessingException extends RuntimeException {
        DataProcessingException(String message, Throwable cause) {
            super(message, cause);
        }
    }
}
```

### Exception Hierarchy in a Service Layer

```java
package com.example.exceptions;

// Domain exception hierarchy — translates low-level exceptions to meaningful domain errors
public class ApplicationException extends RuntimeException {
    private final String errorCode;

    public ApplicationException(String message, String errorCode) {
        super(message);
        this.errorCode = errorCode;
    }

    public ApplicationException(String message, String errorCode, Throwable cause) {
        super(message, cause);
        this.errorCode = errorCode;
    }

    public String getErrorCode() { return errorCode; }
}

class ResourceNotFoundException extends ApplicationException {
    public ResourceNotFoundException(String resourceType, Object id) {
        super(resourceType + " not found with id: " + id, "RESOURCE_NOT_FOUND");
    }
}

class ConflictException extends ApplicationException {
    public ConflictException(String message) {
        super(message, "CONFLICT");
    }
}

class ValidationException extends ApplicationException {
    public ValidationException(String message) {
        super(message, "VALIDATION_ERROR");
    }
}
```

---

## 5. Engineering Decisions

**Checked vs unchecked:**
- Checked exceptions: use when the caller has a realistic chance of recovery and must be forced to consider the failure (e.g., file not found, network timeout with retry).
- Unchecked exceptions: use for programming errors, invalid arguments, unrecoverable domain rule violations, and in service layer code where you do not want to pollute every method signature with `throws`.
- Modern Java (and most frameworks) favor unchecked exceptions in application code. Spring throws unchecked exceptions. JPA throws unchecked exceptions.

**Custom exception design:**
- Create a hierarchy: a base `ApplicationException` → specific subtypes per error category.
- Include relevant state in the exception (error code, resource type, offending value).
- Always preserve the original cause when wrapping.

**When to catch:**
- Catch at boundaries: REST controllers, message consumers, scheduled tasks.
- Translate low-level exceptions (SQLException, IOException) to domain exceptions in the service layer.
- Never catch just to log and rethrow without adding context — it clutters the log with duplicate stack traces.

---

## 6. Common Problems

**Exception swallowing:**
```java
// WORST possible pattern — the error silently disappears
try {
    processPayment();
} catch (Exception e) {
    // nothing — no log, no rethrow
}
```

**Catching Exception or Throwable too broadly:**
```java
// Catches InterruptedException, OutOfMemoryError, everything else
// Completely hides real problems
try { ... } catch (Exception e) { logger.error("Error", e); }

// Fix: catch specific exceptions, let the rest propagate
```

**finally block hiding original exception:**
```java
// If try throws, and finally also throws, the original exception is LOST
BufferedReader br = null;
try {
    br = new BufferedReader(new FileReader("file.txt"));
    // ... throws IOException
} finally {
    if (br != null) br.close();  // if this ALSO throws, original exception is gone
}
// Fix: use try-with-resources instead
```

**Logging and rethrowing without adding context:**
```java
// Creates duplicate log entries — the exception is logged here AND at the top-level handler
try { ... } catch (SQLException e) {
    logger.error("Database error", e);  // logged here
    throw e;                            // and again at the boundary
}
// Fix: either translate (wrap in a domain exception) or just rethrow without logging
```

---

## 7. Production Perspective

- In Spring Boot, annotate a `@ControllerAdvice` class to catch domain exceptions and map them to HTTP responses. Never let `NullPointerException` or `IllegalArgumentException` reach the HTTP response — catch them centrally and return 400/500 with a structured error body.
- Include a unique request ID or correlation ID in every exception and response. This allows tracing a failure from the client error response through logs and all the way to the root cause.
- In async code (CompletableFuture, @Async), exceptions are wrapped in `ExecutionException`. Always call `.getCause()` to get the actual exception before logging or rethrowing.
- `InterruptedException`: when you catch it, either rethrow it or restore the interrupt flag with `Thread.currentThread().interrupt()`. Never swallow it — doing so hides thread interruption signals used by shutdown and cancellation.

---

## 8. Related Topics

- [io-and-nio.md](io-and-nio.md) — IOException and AutoCloseable usage in file I/O
- [Module 04 — Concurrency](../04-concurrency/README.md) — InterruptedException, ExecutionException
- [Module 08 — Production Java](../08-production-java/README.md) — Logging, error responses, global exception handlers
- [Module 09 — Spring Integration](../09-spring-integration/README.md) — @ControllerAdvice, exception translation

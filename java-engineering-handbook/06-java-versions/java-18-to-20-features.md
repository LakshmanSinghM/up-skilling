# Java 18 to 20 Features

## 1. Overview
Java 18–20 served as the bridge between Java 17 and Java 21 LTS: finalizing **UTF-8 as the default charset** (18), **`jwebserver`** (18), **`@snippet` Javadoc tags** (18), **MethodHandle-backed reflection** (18), and deprecating `finalize()` for removal (18), while incubating/previewing Virtual Threads, Structured Concurrency, Scoped Values, and the Foreign Function & Memory (FFM) API.

## 2. Why It Matters
UTF-8 by default (JEP 400 in Java 18) eliminates cross-OS encoding mismatches (`Windows-1252` vs Linux `UTF-8`), while preview features in 19/20 (Virtual Threads, Record Patterns) reached stability in Java 21.

## 3. Internal Working
- **JEP 400 (UTF-8 Default):** `Charset.defaultCharset()` returns `UTF-8` regardless of OS locale unless overridden via `-Dfile.encoding=COMPAT`.
- **JEP 416 (Reflection via MethodHandles):** Replaced bytecode-spinning stub class generation (`sun.reflect.GeneratedMethodAccessor*`) with `MethodHandle` invocation, cutting Metaspace churn.

## 4. Code Implementation
```java
package com.example.versions;

import java.nio.charset.Charset;
import java.util.HashMap;

public class Java18To20Demo {
    public static void main(String[] args) {
        // Java 18+: always UTF-8 across Windows, macOS, and Linux
        System.out.println("Default charset: " + Charset.defaultCharset());

        // Java 19+: HashMap.newHashMap(expectedSize) avoids 0.75 load-factor resizing math errors
        var map = HashMap.<String, String>newHashMap(50);
        map.put("status", "ok");
    }
}
```

## 5. Engineering Decisions
- Do not deploy non-LTS feature releases (18/19/20) to long-lived production clusters—upgrade directly from 17 to 21 LTS.
- Replace any legacy `Object.finalize()` overrides with `AutoCloseable` or `java.lang.ref.Cleaner`.

## 6. Common Problems
- Windows services implicitly relying on Cp1252 files via `new FileReader("legacy.txt")` break silently under Java 18+ unless explicit charset (`Charset.forName("windows-1252")`) is passed.

## 7. Production Perspective
- `jwebserver -p 8080 -d ./static` is built into JDK 18+ for instant local static file testing without installing Python/Nginx.

## 8. Related Topics
- [java-17-features.md](java-17-features.md)
- [java-21-features.md](java-21-features.md)

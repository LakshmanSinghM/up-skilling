# Lab 01: Bytecode Inspection with `javap`

- **Objective:** Inspect bytecode emitted for String `+` concatenation (`invokedynamic`), lambdas (`LambdaMetafactory`), and `try-with-resources` suppressed exception handling.
- **Prerequisites:** JDK 17+.

```java
public class BytecodeLab {
    public String buildGreeting(String name) {
        return "Hello, " + name + "!";
    }
}
```

- **How to Run:**
  ```powershell
  javac BytecodeLab.java
  javap -c -p -v BytecodeLab.class
  ```
- **What to Observe:** Look for `invokedynamic` calling `java/lang/invoke/StringConcatFactory.makeConcatWithConstants` rather than `new StringBuilder()` (which was used pre-Java 9).

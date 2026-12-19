# Lab 03: Set Equality, BigDecimal in TreeSet, and EnumSet

- **Objective:** Demonstrate `TreeSet` (`compareTo`) vs `HashSet` (`equals`/`hashCode`) divergence and `EnumSet` usage.
- **Prerequisites:** JDK 17+.
- **How to Run:** `java SetLab.java`

```java
import java.math.BigDecimal;
import java.util.*;

public class SetLab {
    enum Role { VIEWER, EDITOR, ADMIN }

    public static void main(String[] args) {
        Set<BigDecimal> hashSet = new HashSet<>();
        hashSet.add(new BigDecimal("10.0"));
        hashSet.add(new BigDecimal("10.00"));
        System.out.println("HashSet size (equals checks scale): " + hashSet.size()); // 2

        Set<BigDecimal> treeSet = new TreeSet<>();
        treeSet.add(new BigDecimal("10.0"));
        treeSet.add(new BigDecimal("10.00"));
        System.out.println("TreeSet size (compareTo == 0): " + treeSet.size()); // 1

        // EnumSet bit-vector operations
        EnumSet<Role> roles = EnumSet.of(Role.VIEWER, Role.EDITOR);
        System.out.println("Complement roles: " + EnumSet.complementOf(roles)); // [ADMIN]
    }
}
```

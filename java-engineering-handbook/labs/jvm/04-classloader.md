# Lab 04: ClassLoader Hierarchy & Initialization Order

- **Objective:** Inspect Bootstrap, Platform, and Application ClassLoaders and verify lazy initialization (`Class.forName` with `initialize=false`).
- **Prerequisites:** JDK 17+.
- **How to Run:** `java ClassLoaderLab.java`

```java
public class ClassLoaderLab {
    static class LazyTarget {
        static { System.out.println("LazyTarget <clinit> executed!"); }
    }

    public static void main(String[] args) throws Exception {
        System.out.println("Bootstrap: " + String.class.getClassLoader());
        System.out.println("Platform:  " + java.sql.Driver.class.getClassLoader());
        System.out.println("App:       " + ClassLoaderLab.class.getClassLoader());

        Class<?> c = Class.forName("ClassLoaderLab$LazyTarget", false, ClassLoaderLab.class.getClassLoader());
        System.out.println("Loaded class without initializing: " + c.getSimpleName());
        c.getDeclaredConstructor().newInstance(); // triggers <clinit> now!
    }
}
```

# Object Memory Layout

## 1. Overview

Every Java object on a 64-bit HotSpot heap consists of an **Object Header** (typically 12 bytes with Compressed Oops, or 8 bytes with Java 24 experimental Compact Object Headers), followed by aligned **Instance Data** fields, and **8-byte alignment padding**.

---

## 2. Why It Matters

Wrapping every `int` in `Integer` or storing millions of tiny `Node` objects multiplies memory consumption 4x–6x compared to primitive arrays (`int[]`), driving GC frequency up and hurting CPU L1/L2 cache density.

---

## 3. Internal Working

### 64-bit JVM Object Header (Compressed Oops Enabled — Default for `-Xmx < 32 GB`)
```text
[ Mark Word: 8 bytes ]  -> hashCode, GC age (4 bits), lock state bits
[ Klass Ptr: 4 bytes ]  -> pointer to class metadata in Metaspace (Compressed Class Pointers)
[ Array Len: 4 bytes ]  -> ONLY for arrays!
[ Fields + Padding   ]  -> padded to multiple of 8 bytes (ObjectAlignmentInBytes)
```
- **Example (`new Object()`):** `8 (Mark) + 4 (Klass) + 4 (padding)` = **16 bytes**!
- **Example (`new Integer(42)`):** `12 (Header) + 4 (int value)` = **16 bytes** for a 4-byte integer (4x overhead + reference pointer!).
- **Compressed Oops (`-XX:+UseCompressedOops`):** Shrinks object references from 64 bits (8 bytes) down to 32 bits (4 bytes) by shifting 8-byte aligned heap addresses by 3 bits (`2^32 * 8 = 32 GB` max addressable heap!).

---

## 4. Code Implementation

Use JOL (`org.openjdk.jol:jol-core`) to inspect exact runtime byte layouts:
```java
package com.example.jvm;

// Conceptual layout comparison:
// 1. int[1_000_000]     ~= 4 MB contiguous
// 2. Integer[1_000_000] ~= 4 MB (array of 4-byte compressed refs) + 16 MB (1M Integer objects) = ~20 MB!
public class MemoryLayoutComparison {
    static class UnpaddedExample {
        boolean flag;   // 1 byte
        long id;        // 8 bytes (HotSpot automatically reorders fields: longs/doubles first, ints, shorts/chars, booleans, oops!)
        byte code;      // 1 byte
        // Total: 12 (header) + 8 (long) + 1 (boolean) + 1 (byte) + 2 (padding) = 24 bytes!
    }
}
```

---

## 5. Engineering Decisions

- **Never exceed `-Xmx32g` unnecessarily:** Crossing the ~31.9 GB Compressed Oops boundary disables 32-bit object pointers, instantly jumping every reference from 4 to 8 bytes—meaning a `-Xmx34g` heap actually holds **fewer** objects than `-Xmx31g`!
- **Use primitive arrays / collections (`int[]`, `long[]`, `IntStream`)** in memory-intensive caches and numerical processing.

---

## 6. Common Problems

- **Crossing the 32 GB heap cliff:** Operations teams bumping `-Xmx30g` -> `-Xmx32g` often lose ~15–20% effective heap capacity due to disabled Compressed Oops (`-XX:+PrintFlagsFinal | grep UseCompressedOops`).
- **Ignoring reference overhead in `HashMap<Long, Long>`:** Each entry allocates `HashMap$Node` (32B) + boxed `Long` key (24B) + boxed `Long` value (24B) ≈ **80+ bytes per 16 bytes of actual payload**!

---

## 7. Production Perspective

- Java 24's **Compact Object Headers** (JEP 450, experimental `-XX:+UseCompactObjectHeaders`) merges Mark Word + Klass pointer into a single 64-bit (8-byte) header—cutting heap usage by 10–20% in object-heavy microservices.

---

## 8. Related Topics

- [garbage-collection.md](garbage-collection.md)
- [jvm-flags-and-tuning.md](jvm-flags-and-tuning.md)

# Arrays and Algorithms

## 1. Overview

Arrays in Java are fixed-size, contiguous memory structures with O(1) random access. They are the foundational data structure behind `ArrayList`, `HashMap` (bucket arrays), and most JDK internal structures. The `Arrays` utility class provides sorting, searching, and copying. The JVM uses different sorting algorithms for primitives vs objects.

---

## 2. Why It Matters

Understanding arrays internally explains why `ArrayList` resizing is expensive, why cache-friendly iteration matters for performance, and why `Arrays.sort()` on primitives uses a different algorithm than on objects — an important distinction for interview and optimization discussions.

---

## 3. Internal Working

### Memory Layout

An array in Java is a heap object with:
- An object header (12–16 bytes: mark word + class pointer).
- A 4-byte length field.
- Contiguous element storage.

For a `int[]` of size n: allocates `16 + 4n` bytes (approximately). All elements are contiguous in memory — cache-friendly for sequential iteration.

For an `Object[]` (or `String[]`, `Integer[]`): elements are references (4 or 8 bytes each), pointing to objects elsewhere on the heap. The array itself is contiguous but the referenced objects are scattered.

### Arrays.sort() Algorithm Selection

| Input Type | Algorithm | Stability | Time Complexity |
|-----------|-----------|-----------|----------------|
| `int[]`, `long[]`, `double[]` (primitives) | Dual-pivot Quicksort | Not stable | O(n log n) average |
| `Object[]`, `T[]` (references) | Timsort | Stable | O(n log n) worst case |

**Why different algorithms?**
- Quicksort is not stable but is faster on primitives (no element-swap overhead for references).
- Timsort is stable — required by the `Comparator` contract (`sort` must be stable for objects). Also performs well on partially sorted data.

**Stability matters when:** sorting by multiple fields sequentially. Sort by date, then sort by name — a stable sort preserves the date order within each name group.

---

## 4. Code Implementation

### Array Basics

```java
package com.example.arrays;

import java.util.Arrays;

public class ArrayBasicsDemo {

    public static void main(String[] args) {

        // Declaration and initialization
        int[] scores = new int[5];           // default-initialized to 0
        int[] primes = {2, 3, 5, 7, 11};     // array literal
        String[] names = new String[3];       // elements are null by default

        // Access: O(1)
        System.out.println(primes[2]);        // 5
        System.out.println(primes.length);    // 5 — field, not method

        // Iteration
        for (int score : scores) {
            System.out.print(score + " ");
        }

        // 2D array (array of arrays — rows can have different lengths)
        int[][] matrix = new int[3][4];       // 3 rows, 4 columns
        int[][] jagged = {{1, 2}, {3, 4, 5}, {6}};  // rows of different lengths

        matrix[1][2] = 42;
        System.out.println(matrix[1][2]);     // 42
        System.out.println(jagged[1].length); // 3

        // Arrays.toString and Arrays.deepToString
        System.out.println(Arrays.toString(primes));     // [2, 3, 5, 7, 11]
        System.out.println(Arrays.deepToString(jagged)); // [[1, 2], [3, 4, 5], [6]]
    }
}
```

### Sorting and Searching

```java
package com.example.arrays;

import java.util.Arrays;
import java.util.Comparator;

public class SortingDemo {

    public static void main(String[] args) {

        // Sorting primitives — dual-pivot quicksort
        int[] numbers = {5, 2, 8, 1, 9, 3};
        Arrays.sort(numbers);
        System.out.println(Arrays.toString(numbers));  // [1, 2, 3, 5, 8, 9]

        // Partial sort: sort only indices 1..3 (inclusive start, exclusive end)
        int[] partial = {5, 2, 8, 1, 9, 3};
        Arrays.sort(partial, 1, 4);  // sorts elements at index 1, 2, 3
        System.out.println(Arrays.toString(partial)); // [5, 1, 2, 8, 9, 3]

        // Sorting objects — Timsort
        String[] words = {"banana", "apple", "cherry", "date"};
        Arrays.sort(words);
        System.out.println(Arrays.toString(words));  // [apple, banana, cherry, date]

        // Sorting with Comparator
        String[] byLength = {"banana", "apple", "cherry", "date"};
        Arrays.sort(byLength, Comparator.comparingInt(String::length));
        System.out.println(Arrays.toString(byLength)); // [date, apple, banana, cherry]

        // Reverse order
        String[] reversed = {"banana", "apple", "cherry"};
        Arrays.sort(reversed, Comparator.reverseOrder());
        System.out.println(Arrays.toString(reversed)); // [cherry, banana, apple]

        // Binary search — array MUST be sorted first
        int[] sorted = {1, 3, 5, 7, 9, 11};
        int idx = Arrays.binarySearch(sorted, 7);
        System.out.println(idx);  // 3 (index of 7)

        int missing = Arrays.binarySearch(sorted, 6);
        System.out.println(missing);  // negative: -(insertion point) - 1 = -(3) - 1 = -4
    }
}
```

### Copying Arrays

```java
package com.example.arrays;

import java.util.Arrays;

public class ArrayCopyDemo {

    public static void main(String[] args) {

        int[] original = {1, 2, 3, 4, 5};

        // Arrays.copyOf — new array of specified length
        int[] copy1 = Arrays.copyOf(original, 3);     // [1, 2, 3]
        int[] copy2 = Arrays.copyOf(original, 7);     // [1, 2, 3, 4, 5, 0, 0] — padded

        // Arrays.copyOfRange — from index (inclusive) to index (exclusive)
        int[] range = Arrays.copyOfRange(original, 1, 4);  // [2, 3, 4]

        // System.arraycopy — lowest level, fastest for bulk copy
        // System.arraycopy(src, srcPos, dest, destPos, length)
        int[] dest = new int[5];
        System.arraycopy(original, 1, dest, 0, 3);  // copies 3 elements from index 1
        System.out.println(Arrays.toString(dest));  // [2, 3, 4, 0, 0]

        // Arrays.fill — fill entire array or range with a value
        int[] filled = new int[5];
        Arrays.fill(filled, 7);
        System.out.println(Arrays.toString(filled));  // [7, 7, 7, 7, 7]

        Arrays.fill(filled, 1, 4, 0);  // fill indices 1..3 with 0
        System.out.println(Arrays.toString(filled));  // [7, 0, 0, 0, 7]

        // Arrays.equals and Arrays.deepEquals
        int[] a = {1, 2, 3};
        int[] b = {1, 2, 3};
        System.out.println(a == b);           // false — different references
        System.out.println(Arrays.equals(a, b)); // true — element-wise comparison

        int[][] m1 = {{1, 2}, {3, 4}};
        int[][] m2 = {{1, 2}, {3, 4}};
        System.out.println(Arrays.deepEquals(m1, m2));  // true
    }
}
```

### Common Algorithm Patterns on Arrays

```java
package com.example.arrays;

public class AlgorithmPatternsDemo {

    // Two-pointer: find pair summing to target — O(n) on sorted array
    public static int[] twoSum(int[] sorted, int target) {
        int left = 0, right = sorted.length - 1;
        while (left < right) {
            int sum = sorted[left] + sorted[right];
            if (sum == target) return new int[]{left, right};
            if (sum < target)  left++;
            else               right--;
        }
        return new int[]{};
    }

    // Sliding window: max sum of k consecutive elements — O(n)
    public static int maxSumSubarray(int[] arr, int k) {
        int windowSum = 0;
        for (int i = 0; i < k; i++) windowSum += arr[i];

        int maxSum = windowSum;
        for (int i = k; i < arr.length; i++) {
            windowSum += arr[i] - arr[i - k];  // slide: add new, remove old
            maxSum = Math.max(maxSum, windowSum);
        }
        return maxSum;
    }

    // Rotate array left by d positions — O(n), O(1) space
    // Using reversal algorithm
    public static void rotateLeft(int[] arr, int d) {
        d = d % arr.length;
        reverse(arr, 0, d - 1);
        reverse(arr, d, arr.length - 1);
        reverse(arr, 0, arr.length - 1);
    }

    private static void reverse(int[] arr, int left, int right) {
        while (left < right) {
            int temp = arr[left];
            arr[left++] = arr[right];
            arr[right--] = temp;
        }
    }

    public static void main(String[] args) {
        System.out.println(java.util.Arrays.toString(twoSum(new int[]{1, 3, 5, 7, 9}, 10)));
        // [1, 4] — indices of 3 and 7

        System.out.println(maxSumSubarray(new int[]{2, 1, 5, 1, 3, 2}, 3));
        // 9 — subarray [5, 1, 3]

        int[] arr = {1, 2, 3, 4, 5};
        rotateLeft(arr, 2);
        System.out.println(java.util.Arrays.toString(arr));
        // [3, 4, 5, 1, 2]
    }
}
```

---

## 5. Engineering Decisions

**Array vs ArrayList:**
- Use `int[]` / `long[]` / `double[]` when the size is known, the type is primitive, and performance matters.
- Use `ArrayList<T>` when the size is dynamic, you need collection operations (add, remove, iterate), or you work with generic code.
- Never use `Integer[]` for a simple fixed array of integers — use `int[]`.

**System.arraycopy vs Arrays.copyOf:**
- Both call native code internally. `Arrays.copyOf` is cleaner API for typical use.
- `System.arraycopy` is preferred when copying into a pre-allocated destination (e.g., buffer reuse).

**Sorting stability:**
- Use `Arrays.sort(Object[])` or `List.sort(Comparator)` when stability is needed.
- For primitives, stability is irrelevant — identical primitive values are indistinguishable.

---

## 6. Common Problems

**ArrayIndexOutOfBoundsException:**
```java
int[] arr = {1, 2, 3};
System.out.println(arr[3]);  // index 3 does not exist — indices are 0, 1, 2
// Valid indices: 0 to arr.length - 1
```

**Off-by-one in loops:**
```java
// WRONG: i <= arr.length causes AIOOBE on last iteration
for (int i = 0; i <= arr.length; i++) { arr[i] = 0; }

// CORRECT
for (int i = 0; i < arr.length; i++) { arr[i] = 0; }
```

**Covariant arrays and ArrayStoreException:**
```java
Object[] objects = new String[3];  // compiles — arrays are covariant
objects[0] = "hello";              // fine
objects[1] = 42;                   // ArrayStoreException at RUNTIME — not String
// This is a known Java design flaw. Generics (which are invariant) avoid this problem.
```

**Null elements in Object arrays:**
```java
String[] names = new String[3];
// names[0] is null — iterating without null check → NPE
for (String name : names) {
    System.out.println(name.length());  // NPE on null elements
}
```

---

## 7. Production Perspective

- `ArrayList` resizes by creating a new `Object[]` of 1.5× capacity and copying via `System.arraycopy`. If you know the final size, initialize with capacity: `new ArrayList<>(expectedSize)` to avoid resizing overhead.
- For high-throughput systems, prefer primitive arrays over wrapper collections to avoid boxing overhead. Libraries like Eclipse Collections and primitive maps (from libraries like Koloboke) provide primitive-typed collection alternatives.
- In Spring MVC and Jackson, arrays and `List` are both supported for JSON deserialization. Use `List` in DTOs — it integrates better with stream operations and collection utilities.

---

## 8. Related Topics

- [java-fundamentals.md](java-fundamentals.md) — Memory layout context
- [Module 02 — Collections](../02-collections/README.md) — ArrayList is an array-backed collection
- [Module 03 — Functional Java](../03-functional-java/README.md) — Arrays.stream() converts arrays to streams

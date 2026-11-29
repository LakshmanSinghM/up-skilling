# Java 12 — March 2019

Short feature release. Introduced Switch Expressions as a preview, the Teeing Collector, and several String API additions.

---

## Language Features (Preview)

### Switch Expressions

**Introduced:** Java 12 | **Status:** Preview → Final in Java 14

- **What:** Switch can now be used as an expression (returns a value). New arrow (`->`) case syntax eliminates fall-through.
- **Why:** Traditional switch statement has confusing fall-through behavior and cannot return a value.

```java
// Traditional switch statement — verbose, fall-through risk
int numLetters;
switch (day) {
    case MONDAY:
    case FRIDAY:
    case SUNDAY:
        numLetters = 6; break;
    case TUESDAY:
        numLetters = 7; break;
    default:
        numLetters = 9;
}

// Java 12 switch expression (preview) — arrow syntax, no fall-through
int numLetters = switch (day) {
    case MONDAY, FRIDAY, SUNDAY -> 6;
    case TUESDAY                -> 7;
    default                     -> 9;
};
```

> `yield` keyword for multi-line cases was added in Java 13 (Preview 2). `switch` expressions became Final in Java 14.

**Requires:** `--enable-preview --source 12` to compile in Java 12.

**Revision point:** Arrow cases (`->`) do not fall through. Colon cases (`:`) still fall through. Switch expressions must be exhaustive — the compiler enforces that all cases are covered (or a `default` exists).

---

## String Methods

### String.indent()

**Introduced:** Java 12 | **Status:** Final

- **What:** Adjusts indentation of each line in a multi-line string.
- **Why:** Useful for formatting code output, indented logs, or structured text.

```java
String text = "line1\nline2\nline3";

// Add 4 spaces of indentation to each line
String indented = text.indent(4);
// "    line1\n    line2\n    line3\n"

// Remove up to 2 spaces from each line
String dedented = "    code".indent(-2);
// "  code\n"
```

---

### String.transform()

**Introduced:** Java 12 | **Status:** Final

- **What:** Applies a function to the string and returns the result. Enables fluent chaining.
- **Why:** Allows string transformations without breaking the fluent method call chain.

```java
String result = "  hello world  "
        .strip()
        .transform(s -> s.substring(0, 1).toUpperCase() + s.substring(1))
        .transform(s -> s + "!");
// "Hello world!"

// Equivalent to: apply a pipeline of operations fluently
int length = "  hello  ".strip().transform(String::length);
```

---

### String.describeConstable() and resolveConstantDesc()

**Introduced:** Java 12 | **Status:** Final (part of Constant API - JEP 334)

- **What:** `String` now implements `Constable` and `ConstantDesc` for the constant pool API.
- **Why:** Allows strings to be described as JVM constants for use in method handles and dynamic constant loading.
- **Example:** Primarily used by framework/JVM tooling, not application code.

---

## Collectors

### Collectors.teeing()

**Introduced:** Java 12 | **Status:** Final

- **What:** A collector that feeds elements into two downstream collectors and merges their results.
- **Why:** Avoids iterating a stream twice when you need two aggregations from the same data.

```java
// Compute min and max in a single stream pass
record MinMax(int min, int max) {}

MinMax result = IntStream.of(3, 1, 4, 1, 5, 9, 2, 6)
        .boxed()
        .collect(Collectors.teeing(
            Collectors.minBy(Comparator.naturalOrder()),  // first collector
            Collectors.maxBy(Comparator.naturalOrder()),  // second collector
            (min, max) -> new MinMax(min.get(), max.get()) // merger function
        ));

System.out.println(result); // MinMax[min=1, max=9]

// Compute sum and count simultaneously
record Stats(long sum, long count) {}
Stats stats = Stream.of(1, 2, 3, 4, 5)
        .collect(Collectors.teeing(
            Collectors.summingLong(Integer::longValue),
            Collectors.counting(),
            Stats::new
        ));
```

**Revision point:** `Collectors.teeing()` is equivalent to running two `collect()` calls on the same stream, but in a single pass — O(n) instead of O(2n).

---

## Files

### Files.mismatch()

**Introduced:** Java 12 | **Status:** Final

- **What:** Compares two files and returns the position of the first byte where they differ. Returns -1 if identical.
- **Why:** Efficient file comparison without reading both files entirely into memory.

```java
long pos = Files.mismatch(Path.of("file1.txt"), Path.of("file2.txt"));
if (pos == -1) {
    System.out.println("Files are identical");
} else {
    System.out.println("Files differ at byte: " + pos);
}
```

---

## Number Format

### CompactNumberFormat

**Introduced:** Java 12 | **Status:** Final

- **What:** Formats numbers in a compact, locale-aware form (1K, 1M, 1B).
- **Why:** Useful for dashboards and UI where full numbers are too verbose.

```java
NumberFormat fmt = NumberFormat.getCompactNumberInstance(
        Locale.US, NumberFormat.Style.SHORT);

System.out.println(fmt.format(1_000));       // "1K"
System.out.println(fmt.format(1_500_000));   // "2M"
System.out.println(fmt.format(2_300_000_000L)); // "2B"
```

---

## JVM and GC

### Shenandoah GC (Experimental)

**Introduced:** Java 12 | **Status:** Experimental → Production-ready in Java 15

- **What:** A concurrent GC that performs most work concurrently with the application, targeting very low pause times regardless of heap size.
- **Why:** Similar goals to ZGC — both aim for sub-10ms pauses. Shenandoah compacts the heap concurrently.

```bash
java -XX:+UnlockExperimentalVMOptions -XX:+UseShenandoahGC MyApp
```

---

### G1: Abortable Mixed Collections

**Introduced:** Java 12 | **Status:** Final (JEP 344)

- **What:** G1 can now abort a mixed collection (old-gen GC) if it is taking too long, to stay within the `MaxGCPauseMillis` target.
- **Why:** Previously, G1 could overshoot the pause target on mixed collections. Now it can abort and reschedule.

---

### G1: Promptly Return Unused Committed Memory

**Introduced:** Java 12 | **Status:** Final (JEP 346)

- **What:** G1 now actively returns unused Java heap memory to the OS when idle.
- **Why:** Containerized applications benefit from reduced memory footprint when not under load.

```bash
# Control how aggressively G1 returns memory
-XX:GCTimeRatio=99         # target: 99% time in app, 1% in GC
-XX:MinHeapFreeRatio=10    # start returning when >10% free
-XX:MaxHeapFreeRatio=20    # stop returning when <20% free
```

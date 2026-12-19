# Queue and Deque

## 1. Overview

`Queue` models FIFO processing (or priority-ordered processing via `PriorityQueue`), while `Deque` (double-ended queue) supports insertion/removal at both ends, functioning cleanly as both a FIFO queue and a LIFO stack.

---

## 2. Why It Matters

`java.util.Stack` is a legacy synchronized subclass of `Vector` and should never be used. `ArrayDeque` is faster for both stacks and queues, while `PriorityQueue` powers task schedulers, top-K algorithms, and Dijkstra/merge-K-lists problems.

---

## 3. Internal Working

### `ArrayDeque`
- Backed by a circular resizable `Object[]` with `head` and `tail` indices wrapped using bitwise mask `(index) & (elements.length - 1)` (capacity is a power of 2).
- $O(1)$ amortized `offerFirst`, `offerLast`, `pollFirst`, `pollLast`.
- **Prohibits `null` elements** (`poll()` uses `null` to indicate an empty queue).

### `PriorityQueue`
- Backed by a **binary min-heap** stored in an `Object[]` (`parent = (i - 1) >>> 1`, `left = 2*i + 1`, `right = 2*i + 2`).
- `offer()` / `poll()` are $O(\log N)$ (sift-up / sift-down); `peek()` is $O(1)$.
- Iterating over a `PriorityQueue` (`for-each` or `iterator()`) does **not** yield elements in sorted order—only repeated `poll()` guarantees sorted extraction.

---

## 4. Code Implementation

```java
package com.example.collections;

import java.util.*;

public class QueueDequeDemo {
    record Task(String id, int priority) {}

    public static void main(String[] args) {
        // LIFO Stack using ArrayDeque (preferred over java.util.Stack)
        Deque<String> stack = new ArrayDeque<>();
        stack.push("step-1");
        stack.push("step-2");
        System.out.println(stack.pop()); // step-2

        // FIFO Queue using ArrayDeque
        Queue<String> queue = new ArrayDeque<>();
        queue.offer("job-1");
        queue.offer("job-2");
        System.out.println(queue.poll()); // job-1

        // Min-Heap PriorityQueue (lowest priority number = highest urgency)
        PriorityQueue<Task> pq = new PriorityQueue<>(Comparator.comparingInt(Task::priority));
        pq.offer(new Task("low", 10));
        pq.offer(new Task("critical", 1));
        pq.offer(new Task("normal", 5));

        while (!pq.isEmpty()) {
            System.out.println(pq.poll()); // critical(1), normal(5), low(10)
        }
    }
}
```

---

## 5. Engineering Decisions

- **Use `ArrayDeque`:** Default for stacks (`push`/`pop`), FIFO queues (`offer`/`poll`), and BFS traversals.
- **Use `PriorityQueue`:** Top-K elements ($O(N \log K)$), event/retry timers, merging sorted streams.
- **Use `BlockingQueue` (`ArrayBlockingQueue`, `LinkedBlockingQueue`, `PriorityBlockingQueue`):** Producer-consumer pipelines across threads (covered in Module 04).

---

## 6. Common Problems

- **`add()`/`remove()` vs `offer()`/`poll()`:** `add`/`remove`/`element` throw exceptions on capacity-full or empty; `offer`/`poll`/`peek` return `false`/`null` safely.
- **Mutating priority inside `PriorityQueue`:** Changing an object's `priority` field while it sits in the heap does **not** re-heapify—remove and re-insert instead.
- **Using `PriorityQueue.iterator()` expecting sorted output:** Always drain via `while (!pq.isEmpty()) pq.poll()`.

---

## 7. Production Perspective

- `ScheduledThreadPoolExecutor` uses a variant of a binary heap (`DelayedWorkQueue`) internally to fire scheduled tasks by earliest trigger timestamp.
- Bounded `ArrayBlockingQueue` provides natural backpressure in producer-consumer microservices, preventing OOM under traffic spikes.

---

## 8. Related Topics

- [list-internals.md](list-internals.md)
- [Module 04 — Concurrent Collections](../04-concurrency/concurrent-collections.md)

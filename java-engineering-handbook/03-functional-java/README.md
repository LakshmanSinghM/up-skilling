# Module 03 — Functional Java

Functional interfaces, lambda bytecode mechanics (`invokedynamic`), Stream pipelines, advanced Collectors, `Optional`, method references, and functional composition patterns.

---

## Contents

| File | Concept |
|------|---------|
| [functional-interfaces.md](functional-interfaces.md) | `Function`, `Predicate`, `Consumer`, `Supplier`, primitive specializations |
| [lambdas-and-closures.md](lambdas-and-closures.md) | Effectively final capture, `invokedynamic` vs anonymous classes |
| [stream-api.md](stream-api.md) | Lazy pipelines, stateless vs stateful ops, parallel stream caveats |
| [stream-advanced.md](stream-advanced.md) | `flatMap`, `reduce`, `groupingBy`, `partitioningBy`, custom collectors |
| [optional.md](optional.md) | `Optional` idioms, `orElse` vs `orElseGet`, production anti-patterns |
| [method-references.md](method-references.md) | Static, bound, unbound, and constructor method references |
| [functional-patterns.md](functional-patterns.md) | Decorator/Strategy replacement, validation pipelines, lazy evaluation |

---

## Prerequisites

- [Module 02 — Collections](../02-collections/README.md)

## What Comes Next

- [Module 04 — Concurrency](../04-concurrency/README.md): `CompletableFuture`, `ForkJoinPool`, and parallel stream thread pools.

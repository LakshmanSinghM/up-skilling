# Architectural Patterns

## 1. Overview
Backend Java services balance simplicity against modularity using **Layered Architecture**, **Hexagonal Architecture (Ports & Adapters)**, **CQRS (Command Query Responsibility Segregation)**, and **Modular Monoliths**.

## 2. Why It Matters
Prematurely splitting a startup domain into 15 microservices multiplies network failure modes and distributed transaction pain. Conversely, putting SQL, HTTP headers, and Stripe SDK calls directly inside a single `@Service` class makes unit testing impossible without booting databases.

## 3. Architectures Compared

| Architecture | Core Idea | Best For | Pitfall |
|--------------|-----------|----------|---------|
| **Layered** (`Controller -> Service -> Repository`) | Horizontal technical slices | Standard CRUD microservices | Domain logic leaks into bloated services or controllers |
| **Hexagonal (Ports & Adapters)** | Domain core depends ONLY on inward **Port** interfaces; DB/HTTP/Kafka live in outward **Adapters** | Complex business domains (fintech, billing, booking) | Extra mapper boilerplate (`DomainModel <-> JpaEntity`) |
| **CQRS** | Separate Write model (ACID normalized PG) from Read model (Redis / Elasticsearch / ClickHouse) | Asymmetric read/write loads (100:1) or complex search | Eventual consistency lag on read views |
| **Modular Monolith** | Single deployable JAR with strict package/Spring Modulith boundaries (`orders`, `billing`) | 90% of teams before scaling past ~30–50 engineers | Requires discipline (ArchUnit tests) to stop cross-module DB table joins |

## 4. Code Implementation (Hexagonal Port Boundary)
```java
package com.example.patterns.hexagonal;

// INWARD DOMAIN PORT (Zero Spring / JPA imports!)
public interface AccountRepositoryPort {
    Account load(long accountId);
    void save(Account account);
}

// PURE DOMAIN ENTITY + LOGIC
record Account(long id, long balanceCents) {
    Account withdraw(long amount) {
        if (amount <= 0 || balanceCents < amount) throw new IllegalStateException("Insufficient funds");
        return new Account(id, balanceCents - amount);
    }
}

// APPLICATION USE CASE
class WithdrawUseCase {
    private final AccountRepositoryPort repo;
    WithdrawUseCase(AccountRepositoryPort repo) { this.repo = repo; }
    void execute(long id, long amount) {
        Account updated = repo.load(id).withdraw(amount);
        repo.save(updated);
    }
}
```

## 5. Engineering Decisions
- Enforce module boundaries automatically in CI using **ArchUnit** or **Spring Modulith** (`@ApplicationModuleTest`).
- Start with a **Modular Monolith**; extract a service only when independent scaling, fault isolation, or team autonomy genuinely demands it.

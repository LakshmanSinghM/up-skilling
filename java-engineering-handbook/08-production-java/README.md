# Module 08 — Production Java

Operational patterns that keep Java microservices reliable, observable, secure, and graceful under failure in production containers.

---

## Contents

| File | Concept |
|------|---------|
| [logging-best-practices.md](logging-best-practices.md) | SLF4J/Logback, structured JSON logging, MDC correlation IDs, async appenders |
| [configuration-management.md](configuration-management.md) | Externalized config, containerized JVM sizing, immutable config records |
| [resilience-patterns.md](resilience-patterns.md) | Timeouts, retries with exponential backoff + jitter, circuit breakers, bulkheads |
| [health-and-readiness.md](health-and-readiness.md) | Actuator liveness vs readiness probes, Kubernetes grace periods |
| [metrics-and-tracing.md](metrics-and-tracing.md) | Micrometer Four Golden Signals, Prometheus histograms, OpenTelemetry tracing |
| [security-fundamentals.md](security-fundamentals.md) | Input validation, secret management, deserialization safety, SQL/SSRF defense |
| [shutdown-and-lifecycle.md](shutdown-and-lifecycle.md) | `SIGTERM` graceful shutdown, draining Tomcat/Kafka/DB pools, `ShutdownHook`s |

---

## Prerequisites

- [Module 07 — Performance and Debugging](../07-performance-and-debugging/README.md)

## What Comes Next

- [Module 09 — Spring Integration](../09-spring-integration/README.md)

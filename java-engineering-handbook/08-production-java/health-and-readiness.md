# Health Checks: Liveness vs Readiness

## 1. Overview
Spring Boot Actuator separates **`/actuator/health/liveness`** (is the JVM process deadlocked/broken and needing restart?) from **`/actuator/health/readiness`** (is this pod ready to receive live HTTP traffic from the load balancer?).

## 2. Why It Matters
Putting a PostgreSQL or external API check inside the **liveness** probe causes a catastrophic cascade: when PostgreSQL restarts for 10 seconds, Kubernetes thinks every backend pod is dead, kills all of them, and triggers a cold-start storm!

## 3. Internal Working
- **Liveness (`LivenessState.CORRECT` / `BROKEN`):** Should check *only* internal JVM health (event loop/deadlocks). Never depend on external databases, Redis, or partner APIs!
- **Readiness (`ReadinessState.ACCEPTING_TRAFFIC` / `REFUSING_TRAFFIC`):** Checks internal warmup **plus** critical local dependencies (`db`, `redis`, `diskSpace`). Failing readiness removes the pod from the Kubernetes Service/LoadBalancer endpoints *without* restarting the container.

## 4. Code Implementation
```yaml
# application.yml — Spring Boot 3 Kubernetes Probes
management:
  endpoint:
    health:
      probes:
        enabled: true
      group:
        liveness:
          include: livenessState   # NEVER include db/redis here!
        readiness:
          include: readinessState,db,redis
  health:
    livenessstate:
      enabled: true
    readinessstate:
      enabled: true
```

## 5. Engineering Decisions
- Configure Kubernetes `startupProbe` (`failureThreshold: 30, periodSeconds: 5`) for slower Spring Boot startups so `livenessProbe` doesn't kill a cold-starting pod prematurely.
- Keep `readinessProbe` fast (< 100 ms); do not execute heavy SQL queries in custom `HealthIndicator`s.

## 6. Common Problems
- Exposing `/actuator/env`, `/actuator/heapdump`, or `/actuator/beans` publicly without authentication—massive security vulnerability leaking secrets! Only expose `/actuator/health/**` and `/actuator/prometheus` on an internal management port (`management.server.port: 8081`).

## 7. Production Perspective
- During graceful shutdown (`SIGTERM`), Spring Boot flips `ReadinessState` to `REFUSING_TRAFFIC` while draining active requests.

## 8. Related Topics
- [shutdown-and-lifecycle.md](shutdown-and-lifecycle.md)
- [configuration-management.md](configuration-management.md)

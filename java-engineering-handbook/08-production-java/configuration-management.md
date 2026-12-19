# Configuration Management & Containerized JVM

## 1. Overview
Production Java apps follow the **12-Factor** principle: immutable build artifacts configured purely via environment variables/ConfigMaps, validated strictly at startup using typed `@ConfigurationProperties` records, with container-aware JVM memory limits.

## 2. Why It Matters
Baking `application-prod.yml` secrets into JARs leaks credentials, while unchecked missing properties crash requests at runtime instead of failing fast during deployment rollouts.

## 3. Internal Working
- **Spring Boot Precedence (high -> low):** Command-line args -> OS environment variables (`APP_TIMEOUT_MS` maps to `app.timeout-ms`) -> external `application-{profile}.yml` -> packaged JAR `application.yml`.
- **Containerized JVM (`-XX:+UseContainerSupport`):** JVM reads Linux cgroups (`memory.max`, `cpu.max`). Because default `MaxRAMPercentage` is only `25%`, always configure `65–75%` explicitly while leaving headroom for Metaspace, thread stacks, Direct Memory, and OS buffers.

## 4. Code Implementation
```java
package com.example.production;

import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.validation.annotation.Validated;

@Validated
@ConfigurationProperties(prefix = "app.payment")
public record PaymentClientProperties(
    @NotBlank String baseUrl,
    @Min(100) int connectTimeoutMs,
    @Min(100) int readTimeoutMs
) {}
```

## 5. Engineering Decisions
- Prefer **`@ConfigurationProperties` + `@Validated` on Java `record`s** over scattered `@Value("${...}")` fields—gives startup fail-fast validation, IDE autocomplete, and immutability.
- Store secrets in Kubernetes Secrets / AWS Secrets Manager / Vault injected at runtime, never committed to Git.

## 6. Common Problems
- Setting Kubernetes `limits.memory: 1Gi` and `-Xmx1g` -> Linux OOM-kills the container (`Exit 137`) as soon as Metaspace + Stacks push RSS past 1 GB! Keep `-XX:MaxRAMPercentage=70.0`.
- Using Kubernetes CPU `limits` aggressively with GC threads -> causes CPU CFS throttling spikes; many teams omit CPU `limits` (keep `requests` only) or size GC threads explicitly.

## 7. Production Perspective
- Enable `spring.config.import=optional:configtree:/etc/secrets/` in Kubernetes so mounted secret files bind cleanly as Spring properties without shell env-var exposure.

## 8. Related Topics
- [Module 05 — JVM Flags and Tuning](../05-jvm-internals/jvm-flags-and-tuning.md)
- [health-and-readiness.md](health-and-readiness.md)

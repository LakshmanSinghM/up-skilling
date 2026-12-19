# Metrics and Distributed Tracing (Observability)

## 1. Overview
Production observability rests on three pillars: **Metrics** (Micrometer -> Prometheus/Grafana), **Distributed Tracing** (Micrometer Tracing / OpenTelemetry W3C `traceparent`), and **Structured Logs** (correlated via `traceId`).

## 2. Why It Matters
Averages lie: a 15 ms average latency can hide a 4-second p99 latency experienced by 1 in 100 users. Histogram percentiles (`p95`, `p99`), JVM/Hikari metrics, and distributed spans isolate whether slowness came from GC, Hikari wait, SQL, or a downstream HTTP call.

## 3. Internal Working
- **Micrometer:** Vendor-neutral metrics facade (`Counter`, `Timer`, `Gauge`, `DistributionSummary`).
- **Prometheus Pull Model:** Spring Boot Actuator exposes `/actuator/prometheus` scraped every 15–30s. Enable **SLO histogram buckets** (`percentiles-histogram: true`) rather than client-computed percentiles (`publish-percentiles`) so Grafana/PromQL `histogram_quantile(0.99, ...)` aggregates accurately across multiple pods!
- **OpenTelemetry / Micrometer Tracing:** Propagates `traceId` & `spanId` across HTTP headers, Kafka headers, and into SLF4J MDC automatically in Spring Boot 3.

## 4. Code Implementation
```java
package com.example.production;

import io.micrometer.core.instrument.Counter;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.Timer;
import org.springframework.stereotype.Service;

@Service
public class PaymentMetricsService {
    private final Counter successCounter;
    private final Timer gatewayTimer;

    public PaymentMetricsService(MeterRegistry registry) {
        this.successCounter = Counter.builder("payments.processed")
                .tag("provider", "stripe")
                .register(registry);
        this.gatewayTimer = Timer.builder("payments.gateway.latency")
                .publishPercentileHistogram()
                .register(registry);
    }

    public String charge() {
        return gatewayTimer.record(() -> {
            successCounter.increment();
            return "CHARGED";
        });
    }
}
```

## 5. Engineering Decisions
- **Keep tag cardinality LOW!** Never put `userId`, `orderId`, or unbounded raw URLs (`/orders/12345` instead of `/orders/{id}`) in Micrometer tags—high cardinality explodes Prometheus memory (`OutOfMemory`).
- Track the **Four Golden Signals**: Traffic (RPS), Errors (5xx rate), Latency (`p50/p95/p99` histograms), and Saturation (Hikari pending threads, Tomcat active threads, JVM Old Gen %, CPU).

## 6. Common Problems
- Averaging client-side `p99` percentiles across 10 pods in PromQL (mathematically invalid!). Always export Prometheus histogram buckets (`_bucket`) and aggregate via `histogram_quantile(0.99, sum(rate(http_server_requests_seconds_bucket[5m])) by (le))`.

## 7. Production Perspective
- Monitor `hikaricp_connections_pending` and `hikaricp_connections_acquire_seconds` closely—pending connections > 0 means your DB pool is saturated.

## 8. Related Topics
- [logging-best-practices.md](logging-best-practices.md)
- [health-and-readiness.md](health-and-readiness.md)

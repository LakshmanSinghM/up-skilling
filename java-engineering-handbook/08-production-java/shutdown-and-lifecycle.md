# Graceful Shutdown and Lifecycle

## 1. Overview
Graceful shutdown ensures that when Kubernetes or systemd sends `SIGTERM` during a rolling deployment, the application stops accepting *new* HTTP requests or Kafka messages, finishes *in-flight* requests/transactions cleanly, flushes buffers, and closes DB connection pools before the JVM exits.

## 2. Why It Matters
Abrupt process termination (`SIGKILL`) drops in-flight HTTP responses (502 Bad Gateway errors for users), leaves distributed locks dangling, and risks duplicate/half-processed Kafka offsets.

## 3. Internal Working
1. Kubernetes sends `SIGTERM` to PID 1 **and** removes the pod IP from LoadBalancer endpoints asynchronously!
   - Because kube-proxy/ALB propagation takes 1–3 seconds, a `preStop: sleep 5` hook ensures no new traffic arrives before Tomcat stops accepting connections.
2. Spring Boot (`server.shutdown=graceful`) stops accepting new Tomcat connections while waiting up to `spring.lifecycle.timeout-per-shutdown-phase` (default 30s) for active requests to finish.
3. Spring `SmartLifecycle` destroys beans in reverse phase order: Web server drains -> `@Async` executors await termination -> Kafka consumers commit offsets & leave group -> HikariCP closes DB connections cleanly.

## 4. Code Implementation
```yaml
# application.yml — Zero-downtime rolling deploy settings
server:
  shutdown: graceful

spring:
  lifecycle:
    timeout-per-shutdown-phase: 30s
```

```java
package com.example.production;

import jakarta.annotation.PreDestroy;
import org.springframework.stereotype.Component;

@Component
public class WorkerDrainLifecycle {
    private volatile boolean accepting = true;

    @PreDestroy
    public void onShutdown() {
        accepting = false;
        System.out.println("Stopped intake; draining in-flight buffers...");
    }

    public boolean isAccepting() { return accepting; }
}
```

## 5. Engineering Decisions
- Ensure Java runs as **PID 1** directly (`ENTRYPOINT ["java", "-jar", "app.jar"]`, **exec form**, NOT shell form `ENTRYPOINT java -jar ...`), or `SIGTERM` goes to `/bin/sh` and never reaches the JVM!
- Set Kubernetes `terminationGracePeriodSeconds` slightly higher than Spring's `timeout-per-shutdown-phase` (e.g., `45s` vs `30s`) so K8s doesn't send `SIGKILL` early.

## 6. Common Problems
- Using shell-form `CMD java -jar app.jar` in `Dockerfile`—PID 1 is `sh`, which ignores `SIGTERM`, causing every deployment to wait 30s and get `SIGKILL`ed!
- Long-running non-daemon background threads ignoring `Thread.interrupt()` on shutdown.

## 7. Production Perspective
- Watch rolling deploy 502 error rates in Grafana—adding `server.shutdown=graceful` + K8s `preStop` (`sleep 5`) typically eliminates 100% of deployment-time 502s.

## 8. Related Topics
- [health-and-readiness.md](health-and-readiness.md)
- [Module 04 — Executors and ThreadPoolExecutor](../04-concurrency/executors-and-threadpool.md)

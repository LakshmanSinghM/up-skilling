# JVM Flags and Tuning

## 1. Overview

Production JVM tuning prioritizes **predictable memory bounds**, **diagnostics on failure**, and **container awareness** over exotic micro-optimizations. Java 10+ (and backported to 8u191+) inspects Linux cgroup CPU/memory limits automatically via `-XX:+UseContainerSupport`.

---

## 2. Why It Matters

Running a Spring Boot service inside a 1 GB Docker container with default `-XX:MaxRAMPercentage=25.0` wastes 75% of paid RAM, while omitting `-XX:+HeapDumpOnOutOfMemoryError` leaves you blind when a service crashes at 3 AM.

---

## 3. Internal Working

- **Container Awareness (`-XX:+UseContainerSupport`, on by default):** Reads `/sys/fs/cgroup` memory & CPU quota instead of host `/proc/meminfo`.
  - Default max heap is only **25%** (`MaxRAMPercentage=25.0`) of container memory!
  - In a single-process microservice container (e.g., 2 GB RAM limit), setting `-XX:MaxRAMPercentage=70.0` allocates ~1.4 GB heap while reserving ~600 MB for Metaspace, thread stacks, code cache, and native buffers.
- **CPU Quota & Thread Pools:** `Runtime.getRuntime().availableProcessors()` respects Docker `--cpus` / Kubernetes `limits.cpu` (rounded up!).

---

## 4. Code Implementation

Production baseline JVM command for a Java 17 / 21 Spring Boot container:
```bash
java \
  -XX:InitialRAMPercentage=50.0 \
  -XX:MaxRAMPercentage=70.0 \
  -XX:MaxMetaspaceSize=256m \
  -XX:+UseG1GC \
  -XX:MaxGCPauseMillis=150 \
  -XX:+HeapDumpOnOutOfMemoryError \
  -XX:HeapDumpPath=/var/log/dumps/heap.hprof \
  -XX:+ExitOnOutOfMemoryError \
  -Xlog:gc*:file=/var/log/gc.log:time,uptime:filecount=5,filesize=20m \
  -Djava.security.egd=file:/dev/./urandom \
  -jar /app/service.jar
```

---

## 5. Engineering Decisions

| Flag | Purpose | When to Use |
|------|---------|-------------|
| `-XX:MaxRAMPercentage=70.0` | Dynamic container heap sizing | All Docker/K8s microservices (better than hardcoded `-Xmx`) |
| `-XX:MaxMetaspaceSize=256m` | Caps class metadata growth | Always in production to prevent unbounded native RAM leaks |
| `-XX:+HeapDumpOnOutOfMemoryError` | Captures `.hprof` snapshot on OOM | Always (ensure writable persistent volume or ephemeral disk > `-Xmx`) |
| `-XX:+ExitOnOutOfMemoryError` | Fails fast on OOM instead of zombie state | Always in Kubernetes so K8s restarts the unhealthy pod immediately |
| `-XX:+AlwaysPreTouch` | Zeroes & maps all `-Xms` heap pages at startup | Latency-sensitive apps (prevents OS page-fault stalls later; slightly slower startup) |

---

## 6. Common Problems

- **Setting `-XX:+HeapDumpOnOutOfMemoryError` without disk space or volume mount:** Inside read-only/small container overlay filesystems, dumping a 4 GB heap fails or fills node disk.
- **Not setting `-XX:+ExitOnOutOfMemoryError`:** After an OOM in one background thread, Tomcat can stay partially alive returning 500s while passing shallow `/health` checks!

---

## 7. Production Perspective

- Never copy-paste 30 obscure JVM flags from blog posts (many Java 8 CMS flags like `-XX:+UseConcMarkSweepGC` or `-XX:PermSize` cause JVM startup failure or warnings in Java 17/21!). Start with clean defaults (`G1GC` or `ZGC`), diagnostic flags, and tune only from JFR/GC-log evidence.

---

## 8. Related Topics

- [jvm-architecture.md](jvm-architecture.md)
- [garbage-collection.md](garbage-collection.md)
- [Module 08 — Configuration Management](../08-production-java/configuration-management.md)

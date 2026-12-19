# JVM Flags Reference

## 1. Overview

Curated reference of verified HotSpot diagnostic, memory, GC, and container flags for Java 17 and Java 21 production systems.

---

## 2. Why It Matters

Java 8 → 17/21 deprecated and removed dozens of flags (`PermSize`, `UseConcMarkSweepGC`, `PrintGCDetails`, `UseBiasedLocking`, `--illegal-access`). Knowing the modern flags avoids startup crashes and ensures observability on failure.

---

## 3. Memory & Container Flags

| Flag | Default / Purpose | Recommendation |
|------|-------------------|----------------|
| `-Xms<size>` / `-Xmx<size>` | Initial & max heap | Set equal on dedicated VMs; prefer `%` flags in Docker/K8s |
| `-XX:InitialRAMPercentage=50.0` | Initial heap % of container limit | 50.0 |
| `-XX:MaxRAMPercentage=70.0` | Max heap % of container limit (default 25.0!) | 65.0–75.0 (keep `-Xmx < 32 GB` for Compressed Oops) |
| `-XX:MaxMetaspaceSize=256m` | Caps native class metadata | Always set explicitly (`256m`–`512m`) |
| `-XX:MaxDirectMemorySize=256m` | Caps off-heap `DirectByteBuffer` | Set when using Netty/Kafka/Lettuce |
| `-Xss256k` / `-Xss512k` | Per-platform-thread stack size (default ~1 MB) | Lower if running hundreds of platform threads |

---

## 4. GC & Logging Flags (Java 11–25)

```bash
# G1 GC (Default)
-XX:+UseG1GC -XX:MaxGCPauseMillis=200 -XX:+DisableExplicitGC

# Generational ZGC (Java 21: explicit -XX:+ZGenerational; Java 23+: default)
-XX:+UseZGC -XX:+ZGenerational

# Unified GC Logging (rotating 5 files x 20MB)
-Xlog:gc*:file=/var/log/gc.log:time,uptime,level,tags:filecount=5,filesize=20m
```

---

## 5. Crash & Diagnostics Flags

```bash
# Capture heap dump + terminate cleanly on OutOfMemoryError
-XX:+HeapDumpOnOutOfMemoryError
-XX:HeapDumpPath=/var/log/heap-oom.hprof
-XX:+ExitOnOutOfMemoryError
-XX:ErrorFile=/var/log/hs_err_pid%p.log

# Inspect all active flags at startup or runtime
java -XX:+PrintFlagsFinal -version
jcmd <pid> VM.flags
```

---

## 6. Removed / Obsolete Flags (Do NOT Use in Java 17/21)
- `-XX:PermSize` / `-XX:MaxPermSize` -> removed in Java 8 (`MaxMetaspaceSize`).
- `-XX:+UseConcMarkSweepGC` -> removed in Java 14 (use G1/ZGC).
- `-XX:+PrintGCDetails` / `-Xloggc` -> removed in Java 9 (use `-Xlog:gc*`).
- `-XX:+UseBiasedLocking` -> removed in Java 21.
- `--illegal-access=permit` -> removed in Java 17 (use `--add-opens`).

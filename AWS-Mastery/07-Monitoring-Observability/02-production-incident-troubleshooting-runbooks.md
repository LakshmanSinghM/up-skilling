# 02. Production Incident Troubleshooting Runbooks (7 Scenarios)

## 1. Systematic Triage Mindset
When an alert fires, **do not guess or blindly reboot ECS tasks** (which wipes live diagnostics). Always isolate **where** in the request path latency/errors jumped:
`Client -> CloudFront/WAF -> ALB -> ECS Spring Boot -> Redis / SQS / RDS / External API`.

---

## 2. Seven Real-World Investigation Playbooks

### Playbook 1: High CPU Usage (ECS Task or RDS)
- **ECS Task CPU ~100%:**
  1. Check ALB `RequestCountPerTarget`—is it simply a traffic surge (let Auto Scaling add tasks)?
  2. Check CloudWatch / Prometheus `jvm_gc_pause_seconds_sum`—when Java heap nears 100%, **G1GC burns 100% CPU thrashing Full GCs**!
  3. Run `ECS Exec` (`aws ecs execute-command`) and capture `jcmd 1 Thread.print` or a 30s JFR recording (`jcmd 1 JFR.start`) to find runaway regex/loops.
- **RDS CPU ~100%:**
  - Open **RDS Performance Insights** immediately -> sort Top SQL by `DBLoad` (`CPU` vs `IO:DataFileRead` vs `Lock:transactionid`). Look for a missing index (`Seq Scan`) or sudden query plan regression (`ANALYZE table;`).

### Playbook 2: Memory Exhaustion / ECS Task Crashes (`Exit Code 137`)
- **Symptom:** ECS Task stops with **`Essential container in task exited` (`exitCode: 137`, `OutOfMemoryError: Container killed due to memory usage`)**.
- **Root Cause:** Linux cgroup OOM killer shot the container because `JVM Heap + Metaspace + Thread Stacks + Direct ByteBuffers` exceeded Fargate `memory`!
- **Fix:**
  - Ensure `-XX:MaxRAMPercentage=70.0` + `-XX:MaxMetaspaceSize=256m` (never omit Metaspace cap or hardcode `-Xmx` = 100% of container RAM!).
  - Attach an ephemeral volume or raise Fargate memory one tier (`2 GB -> 4 GB`) and capture `-XX:+HeapDumpOnOutOfMemoryError` if an unbounded in-memory cache/list is leaking.

### Playbook 3: Slow API Responses (High `p99` Latency)
1. Compare **ALB `TargetResponseTime`** (time Spring Boot took) vs client total time (if ALB is fast `15 ms` while client sees `800 ms`, issue is DNS/TLS/CDN/client network).
2. Open **X-Ray / OTel trace** for a slow `> 1s` traceId -> see whether time went to `HikariPool.getConnection` (DB pool wait!), `PostgreSQL` query, `Redis`, or un-timed-out external HTTP call.
3. Check **ECS `CpuUtilization`** on `t4g`/`t3` EC2s if running on burstable instances—**CPU Credit exhaustion** silently throttles pods!

### Playbook 4: Database Connection Exhaustion
- **Symptom:** Logs show `HikariPool-1 - Connection is not available, request timed out after 3000ms`; RDS `DatabaseConnections` metric flatlined at `max_connections`.
- **Root Cause:** Either (a) ECS scaled out past RDS's `max_connections`, (b) `spring.jpa.open-in-view` (`OSIV`) kept connections open during slow HTTP JSON writes, or (c) an external `RestTemplate`/S3 call ran *inside* `@Transactional`!
- **Fix:** Set `spring.jpa.open-in-view: false`, lower `hikari.maximum-pool-size` (`8–10`), deploy **RDS Proxy**, and keep `@Transactional` strictly around SQL!

### Playbook 5: 5xx Errors Spike (`500` vs `502` vs `503` vs `504`)
- **`HTTP 502` (`HTTPCode_ELB_502_Count`):** Spring Boot closed the connection early or crashed mid-request -> set `server.tomcat.keep-alive-timeout: 65s` (> ALB 60s idle timeout) and inspect CloudWatch Logs around crash timestamp.
- **`HTTP 503` (`HTTPCode_ELB_503_Count`):** Zero healthy targets in ALB Target Group! Check why `/actuator/health/readiness` failed (usually DB/Redis down, or `healthCheckGracePeriodSeconds` too short on startup).
- **`HTTP 504`:** Spring Boot exceeded ALB idle timeout (`60s`) -> trace slow SQL / lock waits (`pg_stat_activity`).
- **`HTTP 500` (`HTTPCode_Target_5XX_Count`):** Application bug or downstream failure -> query CloudWatch Logs Insights `filter level="ERROR"` by `traceId`.

### Playbook 6: ECS Task Crash Loops (Never Becomes `RUNNING`)
Inspect ECS Service **Events** tab + Stopped Task **`stoppedReason`**:
- `ResourceInitializationError: unable to pull secrets or registry auth` -> missing NAT Gateway / VPC Endpoints, or Task Execution Role missing `ecr:GetAuthorizationToken` / `secretsmanager:GetSecretValue`.
- `CannotPullContainerError: manifest unknown` -> CI pushed wrong image tag or wrong CPU architecture (`amd64` image deployed on `arm64` Graviton Fargate!).
- `Task failed ELB health checks` -> Spring Boot took 75s to boot while `healthCheckGracePeriodSeconds` was `0`, or SG forgot `alb-sg -> app-sg:8080`, or Spring Boot listened on `127.0.0.1` instead of `0.0.0.0`!

### Playbook 7: Unexpected Traffic Spikes (Flash Sale / Bot Attack)
1. Check **WAF Sampled Requests** + CloudWatch `RequestCount` by IP/User-Agent—if malicious scraping/bots, tighten WAF rate-based rule (`Block`) immediately.
2. If legitimate spike: verify ECS Auto Scaling hit max tasks, check if ElastiCache hit ratio dropped (**Cache Stampede**), and check RDS `DatabaseConnections` / `CPUUtilization`—shed non-critical load (e.g., disable expensive recommendations) via feature flag in SSM Parameter Store without redeploying!

---

## 3. Module 7 Hands-On Assignment & Knowledge Check
1. **Assignment:** Deploy a Spring Boot app with JSON console logging (`traceId`, `level`, `msg`), trigger a simulated slow endpoint and an error, and write a **CloudWatch Logs Insights** query (or `jq` locally on Docker stdout) filtering `p95` duration and `ERROR` traces.
2. **Knowledge Check:**
   - *Your ECS Service fails with `Exit Code 137`, yet CloudWatch shows JVM heap never hit `-Xmx`. What happened?* -> Container exceeded total cgroup RAM (Heap + Metaspace + Stacks + DirectMemory > Task RAM), or `MaxRAMPercentage` was unset/too high.
   - *ALB emits `502`s randomly under low traffic, and Spring Boot logs show zero errors. Most likely culprit?* -> Tomcat `keep-alive-timeout` (`60s` default or shorter) racing with ALB's `60s` idle timeout! Set Tomcat to `65s`.
   - *Which AWS service tells you who changed an RDS Security Group at 02:14 UTC?* -> **AWS CloudTrail**.

---

## 4. Official References
- [Troubleshooting Amazon ECS Stopped Tasks](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/stopped-task-errors.html)
- [RDS Performance Insights](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/USER_PerfInsights.html)

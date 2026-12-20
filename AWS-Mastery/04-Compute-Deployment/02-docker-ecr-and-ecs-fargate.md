# 02. Docker, Amazon ECR & ECS Fargate End-to-End Deployment

## 1. The Problem
Running `docker compose up` on one EC2 instance breaks on deployment (downtime during container restart), lacks Multi-AZ failover, and provides no automated rollback if a broken Spring Boot release fails `/actuator/health`.

## 2. Why AWS Provides ECR + ECS Fargate
- **Amazon ECR (Elastic Container Registry):** Private, KMS-encrypted Docker registry sitting inside your AWS Region (zero internet pull latency), supporting immutable tags and vulnerability scanning.
- **Amazon ECS on AWS Fargate:** Serverless container orchestrator—you submit a JSON **Task Definition** (`image`, `cpu`, `memory`, `TaskRole`, `ExecutionRole`) and **Service** (`desiredCount`, `ALB`), and AWS provisions isolated Firecracker microVMs per task across Multi-AZ private subnets with zero EC2 patching.

---

## 3. Step 1: Production Multi-Stage Spring Boot `Dockerfile`

```dockerfile
# Stage 1: Build JAR & extract Spring Boot layered JAR for fast ECR layer caching
FROM maven:3.9-eclipse-temurin-21-alpine AS builder
WORKDIR /build
COPY pom.xml .
RUN mvn dependency:go-offline -B
COPY src ./src
RUN mvn package -DskipTests -B && \
    java -Djarmode=layertools -jar target/*.jar extract --destination extracted

# Stage 2: Minimal JRE runtime (non-root user, container-aware JVM flags!)
FROM eclipse-temurin:21-jre-alpine
RUN addgroup -S spring && adduser -S spring -G spring
USER spring:spring
WORKDIR /app

COPY --from=builder /build/extracted/dependencies/ ./
COPY --from=builder /build/extracted/spring-boot-loader/ ./
COPY --from=builder /build/extracted/snapshot-dependencies/ ./
COPY --from=builder /build/extracted/application/ ./

EXPOSE 8080
# Exec form ["..."] is MANDATORY so PID 1 is java and receives SIGTERM on ECS stop!
ENTRYPOINT ["java", \
  "-XX:InitialRAMPercentage=50.0", \
  "-XX:MaxRAMPercentage=70.0", \
  "-XX:MaxMetaspaceSize=256m", \
  "-XX:+UseG1GC", \
  "-XX:+ExitOnOutOfMemoryError", \
  "org.springframework.boot.loader.launch.JarLauncher"]
```

---

## 4. Step 2: Push to Amazon ECR (Immutable Tags)

```bash
# 1. Authenticate Docker to ECR (valid 12h)
aws ecr get-login-password --region ap-south-1 \
  | docker login --username AWS --password-stdin 123456789012.dkr.ecr.ap-south-1.amazonaws.com

# 2. Build & tag with Git commit SHA (NEVER rely on mutable :latest in prod!)
docker build -t 123456789012.dkr.ecr.ap-south-1.amazonaws.com/order-service:git-a1b2c3d .
docker push 123456789012.dkr.ecr.ap-south-1.amazonaws.com/order-service:git-a1b2c3d
```

- **Enable `image_tag_mutability = "IMMUTABLE"`** on prod ECR repos so `git-a1b2c3d` can never be silently overwritten.
- **Attach an ECR Lifecycle Policy** to expire untagged images after 7 days and keep only the last 30 tagged images—preventing creeping ECR storage costs (`$0.10/GB/month`).

---

## 5. Step 3: ECS Fargate Task Definition & Service Architecture

```mermaid
flowchart LR
    ALB["ALB (HTTPS 443 -> HTTP 8080)"] -->|"Target Group\nHealth: /actuator/health/readiness"| T1["Fargate Task 1 (AZ-a)\n1 vCPU / 2 GB RAM\nENI 10.30.10.21"]
    ALB --> T2["Fargate Task 2 (AZ-b)\n1 vCPU / 2 GB RAM\nENI 10.30.11.44"]
    T1 -->|"Service Connect DNS\nhttp://payment-service:8080"| Pay["Payment Service (ECS)"]
    T1 -->|"Task Role (STS)"| S3["S3 / SQS / Secrets Mgr"]
    Fargate["ECS Control Plane\n(Execution Role)"] -.->|"Pulls ECR + Ships stdout"| CW["CloudWatch Logs"]
```

### Critical Task Definition Fields (Spring Boot Checklist)
- **`networkMode: "awsvpc"` (Required for Fargate):** Every task gets its own dedicated VPC ENI + private IP + Security Group.
- **`cpu: "1024"` (1 vCPU) & `memory: "2048"` (2 GB):** With `-XX:MaxRAMPercentage=70.0`, JVM heap caps at `~1.4 GB`, leaving `~600 MB` for Metaspace/threads/OS—preventing ECS **`OutOfMemoryError: Container killed due to memory usage (Exit Code 137)`**!
- **`stopTimeout: 45` (seconds, max 120s on Fargate):** When ECS drains a task, it sends `SIGTERM`, waits `stopTimeout`, and only then sends `SIGKILL`. Must exceed Spring's `timeout-per-shutdown-phase: 25s`!
- **`healthCheck`:** Avoid duplicate curling inside container (`curl` missing in slim alpine); let the **ALB Target Group** probe `/actuator/health/readiness` and set ECS Service `healthCheckGracePeriodSeconds = 60` so Spring Boot has time to boot and warm HikariCP before ALB marks it unhealthy!

---

## 6. Service Discovery, Deployments & Auto Scaling

1. **Service-to-Service Calls (`order-service -> payment-service`):**
   - **ECS Service Connect (Modern Default):** Built-in Envoy sidecar/mesh providing automatic DNS (`http://payment-service:8080`), client-side load balancing across healthy tasks, and retries without creating an internal ALB for every service!
   - **Internal ALB:** Use when you need path routing, mTLS/WAF, or cross-cluster sharing.
2. **Deployment Strategies:**
   - **Rolling Update (`minimumHealthyPercent = 100`, `maximumPercent = 200`):** Starts new tasks, waits for ALB `/actuator/health/readiness` 200 OK, drains old tasks. **Enable ECS Deployment Circuit Breaker + Automatic Rollback** (`deploymentCircuitBreaker: { enable: true, rollback: true }`) so bad releases revert automatically!
   - **Blue/Green (AWS CodeDeploy):** Spins up full Green fleet on a test ALB listener (`:9000`), shifts prod `:443` traffic via instant or canary shift (`10% for 5 min -> 100%`), keeping Blue warm for instant 1-second rollback.
3. **Auto Scaling (Target Tracking):**
   - Scale ECS Service `desiredCount` (`min=2`, `max=20`) on **ALB `RequestCountPerTarget`** (e.g., target 500 RPS/task) or **Average CPU Utilization = 65%**. Never rely on Memory % scaling for Java because G1GC intentionally holds heap near `-Xmx`!

---

## 7. Failure Scenarios & Cost Optimization
- **Crash Loop (`Exit Code 137`):** Heap + Metaspace + Direct memory exceeded Fargate task RAM. Raise task RAM (`2048 -> 4096`) or cap `-XX:MaxRAMPercentage=65.0`.
- **Cost Optimization:** Use **`arm64` (`GRAVITON` on Fargate)** (~20% cheaper!) and run dev/staging or fault-tolerant async SQS consumers on **`FARGATE_SPOT`** (**up to 70% cheaper**!).

---

## 8. Official References
- [Amazon ECS on AWS Fargate](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/AWS_Fargate.html)
- [ECS Service Connect](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/service-connect.html)

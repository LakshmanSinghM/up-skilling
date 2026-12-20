# 25 Senior AWS & Spring Boot Production Interview Questions

## Section A: IAM, STS & Security (1–6)
1. **Q: How does an ECS Fargate Spring Boot container authenticate to S3 and Secrets Manager without static keys?**  
   **A:** ECS injects `AWS_CONTAINER_CREDENTIALS_RELATIVE_URI` pointing to the local metadata endpoint (`169.254.170.2`) backed by the **Task Role** (`taskRoleArn`). AWS SDK v2's `DefaultCredentialsProvider` automatically fetches and rotates temporary STS credentials (`ASIA...`) without any code changes or static keys.
2. **Q: What is the difference between ECS `Task Execution Role` and `Task Role`?**  
   **A:** `Execution Role` is used by the ECS/Fargate agent to pull the ECR Docker image, ship stdout to CloudWatch, and inject startup env secrets. `Task Role` is assumed by your Java application inside the container when calling S3, SQS, KMS, or Secrets Manager at runtime.
3. **Q: Why does IMDSv2 stop SSRF attacks that exploited IMDSv1?**  
   **A:** IMDSv1 accepted naive `GET` SSRF requests to `169.254.169.254`. IMDSv2 requires a `PUT` call with `X-aws-ec2-metadata-token-ttl-seconds` first to obtain a session token, plus hop-limit=1 blocks forwarded container requests.
4. **Q: An IAM Role has `AdministratorAccess`, yet `s3:PutObject` fails with `AccessDenied`. Why?**  
   **A:** Check (a) an explicit `Deny` in the S3 Bucket Policy or AWS Organizations SCP, (b) an IAM Permissions Boundary, or (c) missing `kms:GenerateDataKey` on a custom SSE-KMS key!
5. **Q: How do you cut KMS costs on a bucket with 100M encrypted objects?**  
   **A:** Enable **S3 Bucket Keys** (`bucket_key_enabled = true`), which reuses a temporary bucket key instead of calling KMS per object (up to 99% KMS cost savings).
6. **Q: How does Spring Boot verify Amazon Cognito JWTs without calling Cognito on every HTTP request?**  
   **A:** `spring-boot-starter-oauth2-resource-server` fetches Cognito's public JWKS (`/.well-known/jwks.json`) once, caches the RSA public keys in memory, and validates RS256 signatures locally in `< 1 ms`.

---

## Section B: VPC, Load Balancing & Compute (7–13)
7. **Q: Your ECS task in a private subnet (no NAT GW) has `ecr.api` and `ecr.dkr` Interface Endpoints yet still fails image pulls. Why?**  
   **A:** ECR stores Docker layer blobs in **Amazon S3**—you also need the **free S3 Gateway VPC Endpoint** in that subnet's route table.
8. **Q: Security Groups vs NACLs in production?**  
   **A:** Security Groups are **stateful**, attach per ENI/resource, and allow **SG-to-SG chaining** (`rds-sg` allows `:5432` only from `app-sg`). NACLs are **stateless** subnet firewalls requiring explicit ephemeral (`1024–65535`) return rules—leave NACLs default unless blocking abusive IPs at the subnet boundary.
9. **Q: Why do random `HTTP 502 Bad Gateway` errors appear behind an AWS ALB when Spring Boot logs show no errors?**  
   **A:** Tomcat's default `keep-alive-timeout` (`60s`) raced with ALB's `60s` idle timeout—ALB reused an idle TCP socket at the exact millisecond Tomcat closed it. Fix: set `server.tomcat.keep-alive-timeout: 65s`.
10. **Q: Why shouldn't ECS Target Tracking scale Spring Boot services on Average Memory Utilization?**  
    **A:** G1GC retains allocated heap up toward `-Xmx` rather than immediately returning RAM to Linux, causing memory metrics to stay artificially flat/high regardless of actual request load. Scale on `ALBRequestCountPerTarget` or CPU instead.
11. **Q: What causes ECS `Exit Code 137` on a Java container even when `-Xmx` wasn't reached?**  
    **A:** Linux cgroup OOM killed the container because `JVM Heap + Metaspace + Thread Stacks + Direct ByteBuffers` exceeded Fargate's total task memory. Cap `-XX:MaxRAMPercentage=70.0` + `-XX:MaxMetaspaceSize=256m` and use exec-form `ENTRYPOINT`.
12. **Q: When do you pick EKS over ECS Fargate?**  
    **A:** Pick ECS Fargate for 90% of Spring Boot microservice teams (zero control-plane cost, minimal ops). Pick EKS when multi-cloud portability, Kubernetes operators/CRDs, or an existing 30+ service K8s platform team justifies the operational overhead.
13. **Q: How do you avoid 5-second Java cold starts on AWS Lambda?**  
    **A:** Enable **AWS Lambda SnapStart** (Java 17/21), strip heavy Spring/Tomcat starters for simple SQS/S3 handlers, use `UrlConnectionHttpClient` in SDK v2, and initialize SDK clients statically during INIT.

---

## Section C: Storage, Databases & Caching (14–19)
14. **Q: How do you handle 100 MB user uploads without blowing up Spring Boot heap/threads?**  
    **A:** Mint a 5-minute **S3 Pre-Signed URL** via `S3Presigner` in Spring Boot (`0` network calls), let the browser `PUT` bytes directly to S3, and process S3 -> SQS notifications asynchronously.
15. **Q: Can Spring Boot read queries hit the RDS Multi-AZ synchronous standby?**  
    **A:** No—the Multi-AZ standby is passive for HA (`RPO = 0` failover) only. Deploy an explicit **Read Replica** (or Aurora Reader endpoint) for read scaling.
16. **Q: How does RDS Proxy prevent connection exhaustion during ECS autoscaling or RDS failover?**  
    **A:** It multiplexes thousands of short-lived/autoscaled HikariCP client connections onto a small warm pool of PostgreSQL backend processes and preserves client connections across Multi-AZ failovers instead of forcing 60s DNS re-resolution storms.
17. **Q: Why does Secrets Manager use "alternating users" to rotate RDS passwords?**  
    **A:** Updating a single DB user's password in place breaks in-flight Spring Boot apps whose cached Hikari pools still hold the old password. Alternating `app_a`/`app_b` keeps `AWSPREVIOUS` valid while pools cycle cleanly.
18. **Q: When is `gp3` strictly better than `gp2` on EBS?**  
    **A:** Almost always—`gp3` is ~20% cheaper per GB and provides 3,000 baseline IOPS regardless of volume size (unlike `gp2` scaling 3 IOPS/GB).
19. **Q: When should a Java team choose DynamoDB over RDS PostgreSQL?**  
    **A:** When access patterns are strictly known key-value lookups requiring `< 5 ms` latency at massive scale (carts, idempotency keys, sessions) or serverless Lambda bursts without connection pooling.

---

## Section D: Messaging, CI/CD & Cost (20–25)
20. **Q: SNS + SQS vs Amazon MSK (Kafka) — how do you decide?**  
    **A:** Use SNS + SQS (`$0` idle, zero brokers, built-in DLQ) for standard service decoupling and async jobs. Use MSK only when you genuinely need multi-day **event replay**, log compaction, or Kafka Streams/Debezium CDC.
21. **Q: Why does a SQS message get processed twice even when the consumer didn't crash?**  
    **A:** Processing took longer than `VisibilityTimeout` (default `30s`), so SQS redelivered the message to another worker. Always set `VisibilityTimeout >= 6 × max_processing_time` and enforce DB idempotency!
22. **Q: Why does `MessageGroupId = "default"` cripple SQS FIFO throughput?**  
    **A:** SQS FIFO strictly serializes delivery per `MessageGroupId`—one shared group ID limits your entire ECS fleet to 1 message at a time! Partition by `orderId` or `tenantId`.
23. **Q: How do you safely run Flyway migrations during ECS Rolling / Blue-Green deployments?**  
    **A:** Keep migrations **backward-compatible (Expand-and-Contract)** because `v1` and `v2` Spring containers run simultaneously during cutover; drop old columns only in a *subsequent* release after `v1` is gone.
24. **Q: Why use `lifecycle { ignore_changes = [task_definition, desired_count] }` in ECS Terraform?**  
    **A:** Prevents `terraform apply` from accidentally rolling back live images pushed by GitHub Actions or overriding Auto Scaling's active `desired_count`.
25. **Q: Name 4 immediate FinOps wins for an existing AWS Spring Boot stack.**  
    **A:** (1) Free **S3/DynamoDB Gateway Endpoints** bypassing NAT Gateway, (2) **Graviton (`arm64`)** Fargate/RDS + 1-yr Compute Savings Plans (~20–30% off), (3) **Fargate Spot** for async SQS workers & non-prod, and (4) **EventBridge Scheduler** stopping dev RDS/ECS nights & weekends + capping CloudWatch log retention at 14–30 days.

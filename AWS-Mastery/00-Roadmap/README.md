# AWS Learning Roadmap for Java Backend Engineers

This roadmap bridges your existing backend engineering skills (**Java 17+, Spring Boot 3, PostgreSQL, Redis, Kafka, Docker, Nginx, GitHub Actions, Terraform, Prometheus/Grafana**) directly onto production AWS primitives.

---

## 1. Visual Learning Progression

```mermaid
flowchart LR
    M1["01. AWS Fundamentals\n(Regions, IAM, STS, SDK v2, Orgs)"] --> M3["03. Networking & VPC\n(Subnets, NAT, SG, ALB, Route 53)"]
    M1 --> M2["02. Security & Secrets\n(Secrets Manager, KMS, WAF, Cognito)"]
    M3 --> M4["04. Compute & Deployment\n(EC2, ECR, ECS Fargate, Lambda)"]
    M3 --> M5["05. Storage & Databases\n(S3, RDS PG, Aurora, Redis, DynamoDB)"]
    M4 --> M6["06. Messaging & Events\n(SQS, SNS, EventBridge, MSK)"]
    M5 --> M6
    M4 --> M7["07. Monitoring & Observability\n(CloudWatch, X-Ray, OTel, CloudTrail)"]
    M6 --> M7
    M4 --> M8["08. CI/CD & Terraform\n(GitHub Actions OIDC -> ECR -> ECS)"]
    M7 --> M9["09. Production Architecture\n(Multi-AZ, CDN, DR, Cost, Scale)"]
    M8 --> M9
    M9 --> M10["10. Capstone Projects 1-4"]
```

---

## 2. Existing Stack -> AWS Mental Model Mapping

You already know how to build and run distributed systems locally or on a VPS. Here is what changes on AWS:

| What You Already Use | Self-Managed / Local Mental Model | AWS Production Equivalent | Key Operational Shift |
|---|---|---|---|
| **Docker Compose** | Containers on one host network | **ECS Fargate + ECR + VPC** | Multi-AZ scheduling, ENI per task, zero host OS patching |
| **Nginx** | Reverse proxy + TLS termination | **ALB (L7) + ACM + CloudFront** | Managed auto-scaling proxy + free auto-renewed TLS certs |
| **PostgreSQL** | Single Docker container / VM | **RDS PostgreSQL / Aurora + RDS Proxy** | Automated backups, PITR, Multi-AZ sync failover, connection multiplexing |
| **Redis** | Single Redis container | **ElastiCache Redis** | Managed Replication Groups, cluster mode, IAM/AUTH |
| **Apache Kafka** | Self-hosted brokers / KRaft | **SQS + SNS / EventBridge / Amazon MSK** | Default to **SQS+SNS** for simple queues; use **MSK** only when Kafka semantics (replay/log compaction) are required |
| **`.env` / `application-prod.yml`** | Local files or env vars | **Secrets Manager + Parameter Store + KMS** | IAM-gated retrieval, automatic RDS password rotation, envelope encryption |
| **Prometheus + Grafana + Loki** | Pull metrics + log aggregation | **CloudWatch + X-Ray / Managed Prom & Grafana** | Native VPC/ALB/RDS telemetry + OpenTelemetry W3C tracing |
| **GitHub Actions + SSH deploy** | `scp`/`docker compose up` via SSH | **GitHub OIDC -> ECR -> ECS Blue/Green** | Zero static AWS keys in GitHub Secrets; immutable image digests |

---

## 3. Recommended Phase Schedule (Execution Order)

### Phase 1: Identity, Security & Network Backbone
1. **Module 01 — AWS Fundamentals:** Global infra, IAM policy evaluation, STS temporary credentials, IMDSv2, ECS Task vs Execution roles, AWS SDK for Java v2, Organizations & Budgets. *(Start here immediately.)*
2. **Module 03 — Networking & VPC:** Public vs private subnets, Route tables, NAT Gateway cost/HA trade-offs, Security Groups vs NACLs, ALB/NLB, Route 53, ACM, VPC Endpoints.
3. **Module 02 — Security & Secrets:** Secrets Manager vs SSM Parameter Store, KMS envelope encryption, WAF/Shield, Cognito vs custom JWT, Spring Boot secret injection without restarts.

### Phase 2: Compute, Data & Messaging Core
4. **Module 04 — Compute & Deployment:** EC2/ASG foundations -> **ECR + ECS Fargate** (primary deployment target for Spring Boot) -> EKS (when Kubernetes is justified) -> Lambda + API Gateway.
5. **Module 05 — Storage & Databases:** S3 (presigned URLs, lifecycle tiers), EBS/EFS, RDS PostgreSQL Multi-AZ & Read Replicas, HikariCP + RDS Proxy, ElastiCache Redis, Aurora, DynamoDB.
6. **Module 06 — Messaging & Event-Driven:** SQS Standard vs FIFO, Visibility Timeout, DLQs, SNS fan-out, EventBridge rules, Amazon MSK vs self-managed/Confluent, Spring Boot idempotent consumers.

### Phase 3: Operations, Automation & Scale
7. **Module 07 — Monitoring & Observability:** CloudWatch Logs/Metrics/Alarms, X-Ray + OpenTelemetry, CloudTrail auditing, systematic root-cause runbooks (CPU, OOM, Hikari exhaustion, 502/504s).
8. **Module 08 — CI/CD & Terraform:** Remote S3+DynamoDB/lockfile state, modular Terraform, GitHub Actions OIDC, immutable ECR SHA tags, ECS rolling & CodeDeploy blue/green rollbacks.
9. **Module 09 — Production Architecture:** CloudFront + S3 + ALB + WAF, Multi-AZ vs Multi-Region, Backup/DR (`RPO`/`RTO`), FinOps cost optimization.
10. **Module 10 — Hands-On Projects:**
    - Project 1: Dockerized Spring Boot + Nginx + TLS + PostgreSQL on EC2
    - Project 2: Multi-service Spring Boot ecosystem on ECS Fargate + RDS + Redis + SQS + S3
    - Project 3: Full GitHub Actions OIDC -> ECR -> ECS CI/CD pipeline with rollback
    - Project 4: Millions-of-users architecture with explicit capacity planning math

---

## 4. Cost Safety Guardrails for Hands-On Practice

Before running any infrastructure lab in an AWS account:
- **Never use the Root User** for daily CLI/Console work—enable MFA on root, lock it away, and create an IAM Admin user or IAM Identity Center (SSO) user.
- **Set a `$5–$10` Zero-Spend / Low-Spend AWS Budget** immediately (covered in Module 01, File 05).
- **Watch the #1 Sandbox Bill Killer — NAT Gateways & Idle Load Balancers:** A single NAT Gateway costs ~$32/month (~$0.045/hr) even with zero traffic. Always `terraform destroy` or shut down lab VPC NAT Gateways, ALBs, and RDS instances when done for the day!
- **Use LocalStack** (`localstack/localstack` via Docker) for free local testing of S3, SQS, SNS, Secrets Manager, and DynamoDB with **AWS SDK for Java v2** before deploying to real AWS.

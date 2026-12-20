# AWS Master Roadmap & Production Engineering Notes

A developer-first, production-oriented AWS engineering reference designed specifically for an experienced **Java 17+ / Spring Boot 3.x Backend Engineer**.

This is **not** certification prep or a textbook glossary. Every module starts from real backend engineering problems (container deployment, database connection pooling, secret rotation, event-driven messaging, traffic spikes, p99 latency debugging) and maps AWS services directly to your existing stack: **Java, Spring Boot, PostgreSQL, Redis, Kafka, Docker, GitHub Actions, Terraform, Prometheus/Grafana, and Nginx**.

---

## Repository Structure & Module Progress (100% Complete)

| Directory | Module | Status | Focus Areas |
|---|---|---|---|
| [`00-Roadmap/`](./00-Roadmap/README.md) | **Master Learning Roadmap** | ✅ Completed | Stack mapping, phase progression, cost/lab guardrails |
| [`01-AWS-Fundamentals/`](./01-AWS-Fundamentals/README.md) | **Module 1: AWS Fundamentals** | ✅ Completed | Global infra, IAM evaluation, STS, IMDSv2, ECS Task vs Execution Roles, CLI & Java SDK v2, Orgs & Cost |
| [`02-IAM-Security/`](./02-IAM-Security/README.md) | **Module 2: Security & Secrets** | ✅ Completed | Secrets Manager vs Parameter Store, RDS rotation, KMS envelope encryption, WAF/Shield, Cognito + Spring JWT |
| [`03-Networking-VPC/`](./03-Networking-VPC/README.md) | **Module 3: Networking & VPC** | ✅ Completed | VPC, Subnets, IGW/NAT, SGs vs NACLs, Route 53, ALB vs NLB, ACM TLS, VPC Endpoints |
| [`04-Compute-Deployment/`](./04-Compute-Deployment/README.md) | **Module 4: Compute & Deployment** | ✅ Completed | EC2/ASG, ECR, ECS Fargate, Task Definitions, Blue/Green, EKS overview, Lambda SnapStart + API GW |
| [`05-Storage-Database/`](./05-Storage-Database/README.md) | **Module 5: Database & Storage** | ✅ Completed | S3 Presigned URLs, EBS `gp3`/EFS, RDS PG vs Aurora, RDS Proxy, ElastiCache Redis, DynamoDB |
| [`06-Messaging-Event-Driven/`](./06-Messaging-Event-Driven/README.md) | **Module 6: Messaging & Events** | ✅ Completed | SQS (Standard/FIFO), SNS fan-out, EventBridge, MSK vs Kinesis, Spring Cloud AWS idempotency |
| [`07-Monitoring-Observability/`](./07-Monitoring-Observability/README.md) | **Module 7: Monitoring & Observability** | ✅ Completed | CloudWatch, X-Ray, OpenTelemetry, CloudTrail, Prom/Grafana comparison, 7 incident runbooks |
| [`08-CICD-Terraform/`](./08-CICD-Terraform/README.md) | **Module 8: CI/CD & Terraform** | ✅ Completed | Terraform S3 locking/modules, GitHub Actions OIDC -> ECR -> ECS rolling/circuit-breaker rollback |
| [`09-Production-Architecture/`](./09-Production-Architecture/README.md) | **Module 9: Production Architecture** | ✅ Completed | Multi-AZ blueprint, CloudFront OAC, Rate limiting, DR (`RPO`/`RTO`), Multi-Region, FinOps |
| [`10-Hands-On-Projects/`](./10-Hands-On-Projects/README.md) | **Hands-On Projects (1–4)** | ✅ Completed | EC2+Nginx+PG -> Microservices on Fargate -> CI/CD Automation -> Millions-of-Users Design |
| [`11-Interview-Preparation/`](./11-Interview-Preparation/README.md) | **Senior AWS & Backend Interviews** | ✅ Completed | 25 scenario-based production Q&As across IAM, VPC, ECS, RDS, SQS, CI/CD, and troubleshooting |
| [`12-Cheat-Sheets/`](./12-Cheat-Sheets/README.md) | **Quick-Reference Cheat Sheets** | ✅ Completed | AWS CLI v2, Spring Boot `application-prod.yml` flags, FinOps cost traps |

---

## How to Use This Repository

1. **Follow Sequentially Through Module 03 First:** Networking (`03-Networking-VPC`) and IAM (`01-AWS-Fundamentals` + `02-IAM-Security`) are where 80% of real AWS deployments get stuck.
2. **Use LocalStack / Budgets Before Spinning Cloud Resources:** Set a `$10` AWS Budget alert in Module 01 before launching NAT Gateways or RDS instances.
3. **Run the Java & CLI Snippets:** Every code sample targets **Java 17+**, **Spring Boot 3.x**, and **AWS SDK for Java v2 (`2.x`)**—never legacy v1 (`com.amazonaws.*`).

# Project 2: Production Microservices Ecosystem on ECS Fargate

## Objective
Eliminate single-EC2 bottlenecks by deploying two Spring Boot 3 microservices (**`order-service`** and **`notification-service`**) onto serverless **ECS Fargate** inside Private Subnets, wired with **ALB**, **ECR**, **RDS PostgreSQL**, **ElastiCache Redis**, **SQS**, **S3**, **Secrets Manager**, and **CloudWatch**.

---

## System Topology

```mermaid
flowchart LR
    Client["Client HTTPS"] --> ALB["ALB (:443 ACM TLS)"]
    ALB -->|"/api/orders/*"| OrderSvc["order-service (ECS Fargate x2)"]
    OrderSvc -->|"Cache-Aside"| Redis["ElastiCache Redis"]
    OrderSvc -->|"ACID TX"| RDS[("RDS PostgreSQL Multi-AZ")]
    OrderSvc -->|"Presigned URL"| S3["S3 Receipts Bucket"]
    OrderSvc -->|"OrderCreatedEvent"| SQS["SQS Queue (+ DLQ)"]
    SQS --> NotifSvc["notification-service (ECS Fargate Spot)"]
    OrderSvc -.->|"Fetch Secret"| SM["Secrets Manager"]
    OrderSvc -.->|"JSON Logs"| CW["CloudWatch Logs (30d)"]
```

---

## Implementation Milestones

1. **VPC & Endpoints (Module 03):**
   - 2 AZs (`ap-south-1a`, `ap-south-1b`), Public Subnets (ALB + NAT GW), Private App Subnets (Fargate), Isolated Data Subnets (RDS + Redis).
   - Attach free **S3 Gateway Endpoint**.
2. **Data & Messaging Tier (Modules 05 & 06):**
   - Create RDS PostgreSQL instance + store JSON credentials in **Secrets Manager** (`prod/orders/db`).
   - Create ElastiCache Redis Replication Group (`ssl.enabled=true`).
   - Create S3 private bucket (`block_public_access = true`, S3 Bucket Key enabled).
   - Create SQS `order-events-queue` (`WaitTimeSeconds=20`, `VisibilityTimeout=120`) + `order-events-dlq` (`maxReceiveCount=3`).
3. **Spring Boot Integration (Modules 02, 04, 06):**
   - Build multi-stage JRE 21 `Dockerfile` for both services and push immutable tags to **ECR**.
   - `order-service`: uses `spring.config.import=aws-secretsmanager:prod/orders/db`, caches product prices in Redis, creates orders in RDS, generates S3 receipt presigned URLs, and sends `OrderCreatedEvent` to SQS.
   - `notification-service`: consumes `@SqsListener("order-events-queue")` idempotently (checks `processed_events` table).
4. **IAM Least Privilege (Module 01):**
   - `order-service-task-role`: *only* `secretsmanager:GetSecretValue` (DB secret), `s3:PutObject` (`receipts/*`), and `sqs:SendMessage` (`order-events-queue`).
   - `notification-service-task-role`: *only* `sqs:ReceiveMessage`, `sqs:DeleteMessage`, `sqs:GetQueueAttributes`.

## Verification Checklist
- Kill 1 `order-service` Fargate task manually -> ALB continues serving `200 OK` via task 2 while ECS spins up a replacement.
- Send poison-pill malformed JSON to SQS -> moves cleanly to `order-events-dlq` after 3 attempts without crashing `notification-service`.
- Confirm zero `AWS_ACCESS_KEY_ID` env vars exist anywhere in Task Definitions.

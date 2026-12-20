# Project 4: High-Scale Architecture for Millions of Users

## Objective
Design an AWS architecture supporting **10M registered users**, **1M DAU**, and **100k concurrent flash-sale users** with explicit capacity math—showing where bottlenecks occur and how every AWS component mitigates them.

---

## 1. Explicit Traffic & Capacity Assumptions (Transparent Math)
- **Users:** 10M registered, 1M DAU.
- **Traffic Profile:** Average user makes 30 API calls/day -> `30M req/day ≈ 350 avg RPS`.
- **Peak Multiplier:** Flash-sale peak = **20× average** ≈ **`7,000 peak RPS`** (`85% reads ≈ 6,000 read QPS`, `15% writes ≈ 1,050 write TPS`, plus static CDN assets).
- **Payload & Storage:** ~2 KB avg JSON response (`~14 MB/s` origin egress); ~1M new orders/day (`~2 KB/row` = `~2 GB/day` -> `~730 GB/year` raw + indexes ≈ `~1.5 TB/year`).

---

## 2. Target Architecture

```mermaid
flowchart TB
    Users["100k Concurrent Users"] --> R53["Route 53 + CloudFront + AWS WAF\n(Absorbs 100% static + bot floods)"]
    R53 --> ALB["Multi-AZ ALB (3 AZs)"]
    ALB --> ECS["ECS Fargate Auto-Scaled Fleet\n(12 -> 40 Graviton tasks, 2 vCPU / 4 GB)"]
    ECS --> L1["Local Caffeine L1 (5s hot-key shield)"]
    L1 --> Redis["ElastiCache Redis/Valkey Multi-AZ\n(Absorbs ~90% of 6k read QPS -> ~600 DB read QPS!)"]
    ECS --> Proxy["Amazon RDS Proxy\n(Pools 400 Hikari conns -> ~60 DB conns)"]
    Proxy --> AuroraP[("Aurora PG Primary (Writes: 1,050 TPS)")]
    ECS -->|"Heavy Search / Feeds"| AuroraR[("Aurora Read Replicas x2")]
    ECS -->|"Async Checkout Work"| SQS["SQS Standard + DLQ"] --> Workers["Fargate Spot Workers"]
    AuroraP -.->|"Debezium / DMS / Export"| S3OLAP["S3 Parquet + Athena/ClickHouse"]
```

---

## 3. Component Sizing Justification

1. **Compute (ECS Fargate Graviton):**
   - If 1 `2 vCPU / 4 GB` Spring Boot 3 (Java 21 Virtual Threads) task handles ~350–500 mixed RPS comfortably within `< 50 ms` p99, `7,000 peak RPS` needs **~15–20 tasks** across 3 AZs (baseline `min=10` on 1-yr Savings Plan, burst `max=40`).
2. **Database & Connection Math (Avoiding Exhaustion):**
   - 40 tasks × `hikari.maximum-pool-size: 10` = `400` app connections. **RDS Proxy** multiplexes these cleanly onto ~60–80 backend PostgreSQL connections on an **Aurora `db.r7g.2xlarge`** (8 vCPU / 64 GB RAM).
   - **ElastiCache Redis (`cache.r7g.large` Primary + 2 AZ Replicas):** Absorbs ~90% of product/session reads, shielding Aurora from read saturation.
   - **Monthly Partitioning on `orders`:** Keeps active index working set inside Aurora's shared buffer RAM (`~48 GB`).
3. **Edge, Rate Limiting & Fault Tolerance:**
   - **CloudFront + S3 (OAC):** Serves all images/React bundles with zero ECS CPU impact.
   - **WAF Rate Rule** drops abusive IPs before ALB; **Redis Token Bucket** enforces per-user checkout limits; **SQS + DLQ** decouples emails, webhooks, and analytics spikes cleanly.
   - **Observability:** CloudWatch Alarms on ALB `5XX`, Target `p99`, Hikari pending connections, RDS `CPUUtilization`, and SQS `ApproximateAgeOfOldestMessage`.

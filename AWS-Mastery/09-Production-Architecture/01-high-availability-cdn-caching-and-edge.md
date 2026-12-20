# 01. High-Availability Multi-AZ Architecture, CloudFront CDN & Edge Rate Limiting

## 1. Complete Production Reference Architecture (Spring Boot Microservices)

```mermaid
flowchart TB
    Users["Global Users\n(React / Next.js / Mobile)"] --> R53["Route 53 DNS\n(Alias + Health Checks)"]
    R53 -->|"Static Assets & Media"| CF["Amazon CloudFront (CDN Edge)\n+ AWS WAF + Shield"]
    CF -->|"Origin Access Control (OAC)\nPrivate Bucket!"| S3Static["S3 (Next.js Static / Media Uploads)"]
    R53 -->|"API Traffic (HTTPS)"| WAF_ALB["AWS WAF (Rate Limit + SQLi)\n-> ALB (Multi-AZ Public Subnets)"]
    subgraph VPC["Production Multi-AZ VPC (Private & Isolated Tiers)"]
        ALB -->|"HTTP :8080"| ECS_Order["Order Service\n(ECS Fargate AZ-a & AZ-b)"]
        ALB -->|"HTTP :8080"| ECS_Catalog["Catalog Service\n(ECS Fargate AZ-a & AZ-b)"]
        ECS_Catalog -->|"Cache-Aside (<1ms)"| Redis["ElastiCache Redis/Valkey\n(Multi-AZ Primary + Replica)"]
        ECS_Order -->|"Writes"| Proxy["RDS Proxy"] --> AuroraP[("Aurora PG Primary")]
        ECS_Catalog -->|"Reads"| AuroraR[("Aurora Read Replicas")]
        ECS_Order -->|"Outbox / Events"| SNS_SQS["SNS -> SQS (or MSK Kafka)"]
        SNS_SQS --> Worker["Notification / Invoice Workers\n(Fargate Spot + DLQ)"]
    end
```

---

## 2. CloudFront CDN + S3 Architecture
- **Why Put CloudFront in Front of S3 *and* Even APIs?**
  1. **Lower Latency:** Terminates TLS at the user's nearest AWS Edge Location (e.g., Chennai/Delhi/Frankfurt) and reuses persistent HTTP/2 keep-alive connections back to your origin ALB!
  2. **Cheaper Egress:** Direct S3 internet egress costs `~$0.09/GB`; **S3 -> CloudFront origin fetch is FREE (`$0.00/GB`)**, and CloudFront includes **1 TB/month free egress** + lower per-GB tiers!
  3. **Origin Access Control (OAC):** Keep S3 buckets 100% private (`Block Public Access = ON`) and allow *only* CloudFront's service principal (`cloudfront.amazonaws.com` scoped to your `SourceArn`) to fetch objects.
- **Cache Invalidation Rule:** Version static bundles with content hashes (`app.8f3a1c.js`) + `Cache-Control: public, max-age=31536000, immutable` so you almost never pay for wildcard `/*` CloudFront invalidations.

---

## 3. Three Layers of Rate Limiting (Choose by Need)

| Layer | Best For | Pros | Limitations |
|---|---|---|---|
| **AWS WAF Rate-Based Rule** | Brute-force DDoS / IP flood blocking (`> 500 req / 5 min / IP`) | Stops junk before ALB/ECS wakes up! | IP-based only (can affect shared corporate NAT IPs); 5-min evaluation window |
| **API Gateway Usage Plans** | Partner SaaS API keys (`100 req/sec`, `1M/month` quota) | Zero custom code for B2B throttling | Extra per-request API Gateway cost (`$1–$3.50/1M`) |
| **Spring Boot + ElastiCache Redis (Token Bucket)** | Per-`userId` / per-`tenantId` business limits (`10 exports/min`) | Exact JWT-aware business granularity (`Bucket4j` + Redis) | Hits Spring Boot container before rejecting (`429`) |

**Production Best Practice:** Combine **WAF** at the edge (IP floods) + **Redis Token Bucket** inside Spring/Gateway (per-tenant fairness).

---

## 4. Resilience Patterns Recap Across the Stack
- **Compute:** ≥ 2 Fargate tasks across ≥ 2 AZs (`minimumHealthyPercent=100`).
- **Database:** Multi-AZ RDS/Aurora + **RDS Proxy** + `spring.jpa.open-in-view=false`.
- **Cache:** ElastiCache Multi-AZ Replication Group (`automatic_failover_enabled = true`) + jittered TTLs + stampede locks.
- **Async:** SNS -> SQS with DLQs (`maxReceiveCount=3`) + DB idempotency tables.
- **File Transfers:** Browser uploads directly to S3 via 5-minute **Pre-Signed URLs**, served back through **CloudFront + OAC**.

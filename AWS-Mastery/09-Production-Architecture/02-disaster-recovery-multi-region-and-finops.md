# 02. Disaster Recovery, Multi-Region Architecture & FinOps Cost Optimization

## 1. Disaster Recovery (DR): Aligning Architecture to RPO & RTO

Before designing Multi-Region systems, agree with business stakeholders on two numbers:
- **RPO (Recovery Point Objective):** Maximum acceptable data loss (e.g., *5 minutes* vs *0 transactions*).
- **RTO (Recovery Time Objective):** Maximum acceptable downtime (e.g., *4 hours* vs *30 seconds*).

| DR Strategy | RPO | RTO | Monthly Cost Overhead | AWS Implementation |
|---|---|---|---|---|
| **1. Backup & Restore** | Hours (snapshot interval) | Hours | **~5%** (S3 backup storage) | **AWS Backup** cross-region snapshot copy (`RDS` + `S3` + `DynamoDB`) + Terraform in DR region |
| **2. Pilot Light** | Seconds–Minutes | 10–30 min | **~15–25%** | **Aurora Global DB** read replica running small in DR region; ECS tasks at `desired=0` scaled up on disaster |
| **3. Warm Standby** | Seconds | Minutes | **~40–60%** | Scaled-down live ECS + RDS replica always running in DR region; Route 53 Failover shifts DNS + ASG scales out |
| **4. Multi-Region Active-Active** | ~0 (regional home) or 0 | **Seconds** (automated DNS/Global Accel) | **200%+** | Full ECS + **DynamoDB Global Tables** / Geo-partitioned Aurora/CockroachDB in ≥ 2 regions |

---

## 2. Multi-Region Architecture Patterns

```mermaid
flowchart LR
    Users["Global Users"] --> GA["Route 53 (Latency / Failover)\nor AWS Global Accelerator (Anycast)"]
    GA -->|"Normal: Primary Region"| R1["ap-south-1 (Mumbai)\nALB + ECS + Aurora Primary"]
    GA -.->|"Failover / EU Reads"| R2["eu-central-1 (Frankfurt)\nALB + ECS + Aurora Secondary"]
    R1 -->|"Aurora Global DB Storage Replication (<1s)"| R2
    R1 <-->|"S3 Cross-Region Replication (CRR)"| R2
```

### Real-World Multi-Region Traps
1. **Un-tested DR Plans ("Schrödinger's Backup"):** Backups nobody has ever restored regularly fail during real incidents (missing KMS cross-region key grants, missing Terraform quotas in the DR region). Run quarterly **GameDays** promoting DR snapshots in an isolated account.
2. **Primary Key Collisions in Active-Active:** Never use PostgreSQL `BIGSERIAL` if two regions accept writes—use **UUIDv7** or region-prefixed **Snowflake IDs**.
3. **Cross-Region KMS Keys:** RDS automated backups encrypted with a single-region CMK *cannot* be decrypted in another region unless copied & re-encrypted using a DR-region KMS key (`AWS Backup` automates this!).

---

## 3. Production FinOps & Cost Optimization Playbook

Top high-impact levers that cut AWS bills **30–60%** without sacrificing reliability:

1. **AWS Compute Savings Plans (1-Year, No Upfront):** Cuts EC2, **ECS Fargate**, and **Lambda** bills by **~20–30%** automatically with full flexibility across regions and families (buy only for your steady 24/7 baseline!).
2. **Fargate Spot & EC2 Spot:** Use **`FARGATE_SPOT`** capacity providers for non-prod environments, batch jobs, and fault-tolerant **SQS/Kafka consumers** (**up to 70% discount**; Spring handles `SIGTERM` 2-minute interruption warning cleanly!).
3. **Graviton (`arm64` / `m7g` / `r7g` / `db.t4g`):** Switch Java 17/21 Docker images and RDS/ElastiCache nodes to Graviton for **~20% lower cost + better performance**.
4. **Eliminate NAT Gateway Waste:** Attach **free S3 & DynamoDB Gateway Endpoints**; add ECR/Logs Interface Endpoints if shipping > 300 GB/month.
5. **Non-Prod Auto-Stop:** Shut down `dev`/`staging` ECS services (`desiredCount = 0`) and stop non-prod RDS instances nightly (`10 PM – 8 AM`) + weekends via **EventBridge Scheduler**—cuts non-prod bills by **~65%**!
6. **S3 Lifecycle + CloudWatch Retention:** Cap CloudWatch Log Groups at 14–30 days (`retention_in_days`), and move > 30-day S3 logs/exports to `Glacier Instant Retrieval` / `Intelligent-Tiering`.

---

## 4. Knowledge Check (Module 9)
1. *How does CloudFront + OAC reduce both S3 costs and security exposure?* -> Keeps S3 completely private (`Block Public Access = ON`), waives origin-fetch egress from S3 to CloudFront, and serves cached assets from edge PoPs globally.
2. *Your fintech compliance requires `RPO < 5 seconds` and `RTO < 2 minutes` across regions, with `99%` of users in India. Which DR strategy fits best without 2x Active-Active complexity?* -> **Warm Standby / Pilot Light with Aurora Global Database** (`< 1s` storage replication to DR region + Route 53 health-checked failover).
3. *Why shouldn't you use Fargate Spot for a 1-task synchronous checkout service?* -> Spot tasks can be reclaimed with a 2-minute `SIGTERM` notice when AWS capacity tightens—keep critical synchronous baseline on On-Demand/Savings Plans and put async queue workers on Spot!

---

## 5. Official References
- [AWS Well-Architected Reliability & Cost Pillars](https://docs.aws.amazon.com/wellarchitected/latest/framework/welcome.html)
- [Amazon Aurora Global Databases](https://docs.aws.amazon.com/AmazonRDS/latest/AuroraUserGuide/aurora-global-database.html)

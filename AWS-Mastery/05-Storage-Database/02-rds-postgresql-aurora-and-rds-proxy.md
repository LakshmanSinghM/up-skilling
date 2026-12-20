# 02. RDS PostgreSQL, Amazon Aurora, RDS Proxy & AWS DMS

## 1. The Problem
Running PostgreSQL on a raw EC2 VM forces you to engineer WAL archiving, Point-In-Time Recovery (PITR), OS patching, and automated standby failover scripts yourself. And even on managed RDS, scaling Spring Boot Fargate from 5 to 80 tasks (`Hikari maxPoolSize=20` each = **1,600 connections!**) crashes PostgreSQL with connection exhaustion or causes 60-second DNS-caching blackouts during failover.

---

## 2. RDS PostgreSQL vs Amazon Aurora PostgreSQL

| Dimension | RDS PostgreSQL (Multi-AZ) | Amazon Aurora PostgreSQL |
|---|---|---|
| **Storage Engine** | EBS volumes (1 primary + 1 sync standby in AZ2) | **Shared distributed cluster storage** (6 copies across 3 AZs!) |
| **Failover Time** | **60–120 seconds** (DNS flip + crash recovery) | **< 15–30 seconds** |
| **Read Replicas** | Up to 15 async replicas (each duplicates full storage disk!) | Up to **15 low-lag replicas** (< 10–20 ms lag) sharing cluster storage (**zero extra disk cost!**) |
| **Storage Scaling** | Manual or autoscaling ceiling | Auto-grows up to 128 TB dynamically |
| **Cost** | Lower baseline for small/medium DBs (`db.t4g` / `db.m7g`) | ~20–30% higher instance price + I/O charges (or `Aurora I/O-Optimized`) |
| **When to Use** | Standard prod apps (< 10k TPS, 1–3 replicas) | High-scale prod needing **< 30s failover**, rapid read scaling, or **Aurora Serverless v2** |

---

## 3. High Availability, Backups & PITR

```mermaid
flowchart LR
    ECS["Spring Boot Fargate\n(HikariCP Pool: 10 per task)"] -->|"TCP 5432"| Proxy["Amazon RDS Proxy\n(Multiplexes 1000s -> 40 DB conns)"]
    Proxy -->|"Writes + Read-After-Write"| Primary[("RDS Primary (AZ-a)")]
    Primary -->|"Sync Block Replication"| Standby[("Multi-AZ Standby (AZ-b)\nNo read traffic!")]
    Primary -->|"Async Stream"| RR[("Read Replica (AZ-b/c)\nBI / Heavy Reads")]
    Primary -.->|"Continuous WAL + Daily Snapshots"| S3Bak["S3 Backup Vault (PITR to any second!)"]
```

- **Multi-AZ Standby is NOT a Read Replica:** You cannot run `SELECT` queries on the synchronous Multi-AZ standby—it exists purely for High Availability (`RPO = 0`). To offload read queries, create an explicit **Read Replica** (and remember replication is asynchronous—expect milliseconds of lag!).
- **Automated Backups & PITR:** RDS takes daily snapshots + ships WAL logs to S3 every 5 minutes—allowing **Point-In-Time Recovery (PITR)** to any second within the retention window (1–35 days). Always set **`deletion_protection = true`** in Terraform for prod RDS!

---

## 4. Connecting Spring Boot, HikariCP & RDS Proxy

### HikariCP Sizing Formula & DNS Caching Trap
- PostgreSQL forks an OS process per connection (`~5–10 MB RAM` + context switching). Optimal active DB connections ≈ `(CPU cores × 2) + effective_spindle_count`—often **20–50 total** across all pods!
- **Spring Boot DNS TTL Trap:** By default when a security manager isn't active, modern Java caches positive DNS lookups for 30s (`networkaddress.cache.ttl=30`), or older frameworks cached forever! During an RDS Multi-AZ failover, the CNAME changes IP—keep `networkaddress.cache.ttl=5` or route through **RDS Proxy**!
- **Why Amazon RDS Proxy Exists:** Sits in the VPC between ECS/Lambda and RDS, pooling thousands of client TCP connections into a small steady pool of PostgreSQL connections, **plus** preserving connections across failover (cutting failover app interruption by ~66%!).

```yaml
# application-prod.yml — Tuned for RDS PostgreSQL / Aurora
spring:
  jpa:
    open-in-view: false # CRITICAL: never hold Hikari connections during JSON serialization!
  datasource:
    url: jdbc:postgresql://prod-pg-proxy.proxy-xxxx.ap-south-1.rds.amazonaws.com:5432/orders_db?sslmode=verify-full
    hikari:
      maximum-pool-size: 10        # Keep small per Fargate task!
      minimum-idle: 2
      connection-timeout: 3000     # Fail fast (3s) instead of hanging Tomcat 30s
      max-lifetime: 1200000        # 20m — recycle gracefully before RDS Proxy idle timeouts
```

---

## 5. AWS DMS (Database Migration Service)
- **When to Use:** Zero-downtime migration from on-prem/EC2 PostgreSQL/MySQL into RDS/Aurora (or cross-engine Oracle -> PostgreSQL using AWS SCT + DMS **Full Load + CDC** ongoing replication).
- **Important Caveat:** DMS does **not** migrate secondary indexes, sequences, foreign keys, or stored procedures cleanly during schema creation—run **Flyway/Liquibase** (or `pg_dump --schema-only`) first, let DMS sync rows + CDC, then swap DNS!

---

## 6. Failure Scenarios & Cost Control
- **Failure — `FATAL: remaining connection slots are reserved for non-replication superuser connections`:** ECS scaled to 50 tasks × `maximum-pool-size: 25` = 1,250 connections on a `db.m6g.large` (`max_connections ~ 850`). **Fix:** Lower per-task Hikari pool (`5–10`) and deploy **RDS Proxy**.
- **Cost:** Turn on **RDS Storage Autoscaling** (with a sensible `max_allocated_storage` cap), buy **1-Year Reserved Instances** (~30–40% savings) for steady prod DBs, and use **`db.t4g` / Aurora Serverless v2** only for spiky or non-prod DBs.

---

## 7. Official References
- [Amazon RDS Multi-AZ Deployments](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/Concepts.MultiAZ.html)
- [Amazon RDS Proxy](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/rds-proxy.html)

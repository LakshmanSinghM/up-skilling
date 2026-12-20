# Module 05: Database & Storage

## Engineering Objective
Select and operate AWS storage and managed database services for Spring Boot systems—offloading file bytes to S3 presigned URLs, running resilient Multi-AZ RDS PostgreSQL / Aurora with HikariCP & RDS Proxy, caching with ElastiCache Redis, and knowing when DynamoDB beats relational stores.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-s3-ebs-and-efs-storage.md](./01-s3-ebs-and-efs-storage.md) | S3 storage classes, Lifecycle tiers, **Pre-Signed URLs** (`S3Presigner`), EBS (`gp3` vs `gp2`), EFS |
| [02-rds-postgresql-aurora-and-rds-proxy.md](./02-rds-postgresql-aurora-and-rds-proxy.md) | RDS PostgreSQL vs Aurora, Multi-AZ failover, Read Replicas, PITR, **HikariCP + RDS Proxy**, AWS DMS |
| [03-elasticache-redis-and-dynamodb.md](./03-elasticache-redis-and-dynamodb.md) | ElastiCache Redis topologies + Spring Boot Lettuce, DynamoDB access patterns & Java Enhanced Client, Million-User DB Blueprint, Assignment & Knowledge Check |

---

## Prerequisites
- [Module 03 — Networking & VPC](../03-Networking-VPC/README.md) (Isolated DB Subnets, S3 Gateway Endpoint).

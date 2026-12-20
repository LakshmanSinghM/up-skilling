# 03. ElastiCache Redis, DynamoDB & Millions-of-Users DB Blueprint

## 1. The Problem
Serving 50,000 QPS directly from RDS PostgreSQL drives CPU to 100% and requires massive `$2,000+/mo` DB instances—even when 90% of queries read identical product catalogs, user sessions, or rate-limit counters.

---

## 2. Amazon ElastiCache for Redis (Valkey)

*(Note: AWS also offers **Amazon ElastiCache for Valkey**—the Linux Foundation open-source Redis fork—at ~20–30% lower pricing with full Redis protocol compatibility!)*

| Topology | Max Memory / Throughput | When to Use |
|---|---|---|
| **Cluster Mode Disabled (Primary + 1–5 Replicas)** | Limited to RAM of **1 node** (e.g. `cache.r7g.xlarge` = 26 GB); reads scale across replicas | **Default for 90% of Spring Boot apps** (sessions, distributed locks, catalog cache < 50 GB; supports multi-key `MGET`/Lua naturally) |
| **Cluster Mode Enabled (Sharded)** | Shards across up to **500 nodes** (TB-scale RAM, millions of ops/sec) | Massive caches > 50–100 GB or write throughput exceeding 1 primary core |

### Spring Boot 3 Integration (TLS + Replica Reads)
```yaml
spring:
  data:
    redis:
      host: master.prod-cache.xxxx.aps1.cache.amazonaws.com
      port: 6379
      ssl:
        enabled: true   # Enforce in-transit encryption enabled on ElastiCache Replication Group!
      timeout: 500ms    # Fail fast & fall back to DB if Redis blips!
```
- **Failure Scenario — Redis Outage Collapses RDS:** Never let Redis failure crash endpoints with 500s on read-through caches unless strict lock/rate-limit consistency requires it—wrap cache reads in a circuit breaker or try/catch fallback to DB (with rate protection).
- **Security:** Place ElastiCache in **Isolated Data Subnets**, enable **Encryption at rest + in transit (TLS)**, and use **Redis AUTH token** (from Secrets Manager) or **IAM Auth for ElastiCache**!

---

## 3. Amazon DynamoDB (When NoSQL Beats RDS)

### When to Use DynamoDB
- Predictable single-digit millisecond latency (`< 5 ms` at **1M+ QPS**) for simple key-value / known access-pattern lookups: **shopping carts, user notification feeds, idempotency stores, session state, IoT/clickstreams**.
- Serverless pay-per-request (**On-Demand**) scaling to zero or bursting effortlessly without connection pooling (great for AWS Lambda!).

### When NOT to Use DynamoDB
- Ad-hoc reporting, dynamic multi-filter search (`WHERE age > 25 AND city = 'BLR' ORDER BY created_at`), complex multi-table relational joins, or rapid unknown access-pattern iteration (**use PostgreSQL**!).

### Java SDK v2 `DynamoDbEnhancedClient` Example
```java
package com.example.aws.storage;

import software.amazon.awssdk.enhanced.dynamodb.*;
import software.amazon.awssdk.enhanced.dynamodb.mapper.annotations.*;

@DynamoDbBean
public class IdempotencyRecord {
    private String idempotencyKey;
    private String responseJson;
    private Long expiresAtEpochSec; // Bind to DynamoDB TTL attribute for FREE auto-cleanup!

    @DynamoDbPartitionKey
    public String getIdempotencyKey() { return idempotencyKey; }
    public void setIdempotencyKey(String k) { this.idempotencyKey = k; }

    public String getResponseJson() { return responseJson; }
    public void setResponseJson(String r) { this.responseJson = r; }

    public Long getExpiresAtEpochSec() { return expiresAtEpochSec; }
    public void setExpiresAtEpochSec(Long t) { this.expiresAtEpochSec = t; }
}
```
- **Hot Partition Trap:** Never pick a low-cardinality Partition Key (like `status = "PENDING"` or `date = "2026-12-20"`), which forces all writes onto 1 partition (`1,000 WCU` limit -> `ProvisionedThroughputExceededException`). Use high-cardinality keys (`userId`, `orderId`, or sharded suffixes).

---

## 4. Designing a Database Architecture for Millions of Users

```mermaid
flowchart LR
    API["Spring Boot ECS Fleet"] -->|"1. Hot Reads (90% hit)"| Redis["ElastiCache Redis/Valkey\n(Multi-AZ Replication Group)"]
    API -->|"2. High-Write Idempotency / Carts"| DDB["DynamoDB (On-Demand + TTL)"]
    API -->|"3. Transactional Orders"| Proxy["RDS Proxy"]
    Proxy -->|"Writes"| AuroraP[("Aurora PostgreSQL Primary")]
    API -->|"4. Heavy Read Queries"| AuroraR[("Aurora Read Replicas x3")]
    AuroraP -->|"5. S3 Exports / CDC"| OLAP["ClickHouse / Athena + S3 Parquet"]
```

- **Capacity Planning Rule:** With 5M DAU and 80% reads / 20% writes (~15,000 peak read QPS, ~3,000 peak write TPS):
  - **ElastiCache Redis** absorbs ~85–90% of reads -> RDS Read Replicas see only ~2,000 QPS.
  - **Aurora Primary** handles 3,000 ACID write TPS cleanly via **RDS Proxy** (keeping DB connections ~40–60 instead of 1,000+).
  - **Partition `orders` monthly** and offload > 90-day analytics to S3/OLAP.

---

## 5. Module 5 Hands-On Assignment & Knowledge Check
1. **Assignment:** Start LocalStack (`SERVICES=s3,dynamodb`), implement `MediaPresignService.createUploadUrl(...)`, upload a test file using `curl -X PUT -T test.txt "<presignedUrl>"`, and verify it exists in LocalStack S3.
2. **Knowledge Check:**
   - *Why is `gp3` almost always better than `gp2` on EBS?* -> Cheaper per GB and delivers 3,000 baseline IOPS independent of disk size.
   - *Can Spring Boot read queries hit the synchronous RDS Multi-AZ standby?* -> **No**; Multi-AZ standby is passive HA only—create an explicit **Read Replica** for read scaling.
   - *Why does DynamoDB pair better with AWS Lambda than direct RDS PostgreSQL?* -> DynamoDB uses stateless HTTPS API calls with no TCP connection pool limit, whereas Lambda bursts exhaust PostgreSQL `max_connections` without RDS Proxy.

---

## 6. Official References
- [Amazon ElastiCache for Redis / Valkey](https://docs.aws.amazon.com/AmazonElastiCache/latest/red-ug/WhatIs.html)
- [DynamoDB Enhanced Client (Java SDK v2)](https://docs.aws.amazon.com/sdk-for-java/latest/developer-guide/examples-dynamodb-enhanced.html)

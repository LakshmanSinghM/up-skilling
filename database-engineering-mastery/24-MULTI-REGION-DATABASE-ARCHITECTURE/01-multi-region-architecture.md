# Module 24: Multi-Region Database Architecture

## 1. Learning Objectives
- Compare Single-Region, Active-Passive (DR), and Active-Active Multi-Region topologies.
- Quantify speed-of-light RTT latency constraints across India (`ap-south-1`), Europe (`eu-central-1`), and US (`us-east-1`).
- Implement geo-partitioning for data residency compliance (GDPR, India DPDP Act).
- Understand conflict resolution strategies: Last-Write-Wins (LWW), CRDTs, and regional ownership.

## 2. Prerequisites
- Module 17 (Replication & High Availability), Module 19 (Distributed Databases & Consensus).

## 3. Speed of Light & Cross-Region Latency Reality
Even over fiber-optic cables (~200,000 km/s), physical round-trip times (RTT) cannot be beaten:

| Route | Approximate RTT | Impact on Synchronous Consensus (Raft/Paxos) |
|-------|----------------|-----------------------------------------------|
| `ap-south-1` (Mumbai) ↔ `eu-central-1` (Frankfurt) | ~115–130 ms | Every synchronous cross-region commit pays ≥ 120 ms |
| `eu-central-1` (Frankfurt) ↔ `us-east-1` (Virginia) | ~85–95 ms | ~90 ms write floor |
| `us-east-1` (Virginia) ↔ `ap-south-1` (Mumbai) | ~185–210 ms | ~200 ms write floor |

**Rule of Thumb:** Synchronous multi-region writes across 3 continents cap throughput per row/transaction and add 100–200 ms to write latency. Prefer **regional home-pinning** or **async cross-region replication** unless global serializability (Spanner/CockroachDB) is legally/financially mandated.

## 4. Topologies Compared

```mermaid
flowchart TB
    subgraph ActivePassive["Active-Passive (DR + Read Replicas)"]
        US_P[("US Primary (R/W)")] -->|"Async Streaming"| EU_R[("EU Read Replica (R/O)")]
        US_P -->|"Async Streaming"| IN_R[("India Read Replica (R/O)")]
    end
    subgraph ActiveActive["Active-Active Geo-Partitioned"]
        IN_Node[("India Primary (IN Users)")] <-->|"Async CDC / Conflict Res"| EU_Node[("EU Primary (EU Users)")]
        EU_Node <-->|"Async CDC / Conflict Res"| US_Node[("US Primary (US Users)")]
    end
```

| Topology | Write Latency | Read Latency | RPO on Region Failure | Complexity |
|----------|--------------|--------------|-----------------------|------------|
| **Single-Region Multi-AZ** | < 2 ms | < 2 ms | ~0 (sync standby in AZ2) | Low |
| **Multi-Region Active-Passive** | Local in primary; +120ms for remote users | < 5 ms via local read replica | Seconds (async lag) | Medium |
| **Multi-Region Active-Active (Regional Home)** | < 5 ms (pinned to user's home region) | < 5 ms | 0 for unaffected regions; seconds for failed region | High |
| **Global Distributed SQL (CockroachDB / Spanner)** | 50–150 ms (Raft quorum) | < 5 ms (follower reads) | **0** (survives whole region loss) | Very High |

## 5. Data Residency & Geo-Partitioning
Regulations like **EU GDPR** and **India DPDP Act / RBI Payment Localization** often require citizen data to physically reside within regional borders.

### PostgreSQL Geo-Routing / CockroachDB Geo-Partitioning Example
```sql
-- Standard PostgreSQL: Region-scoped schema/database deployment
-- Each regional cluster owns its citizens' PII locally; only anonymized aggregates replicate globally.
CREATE TABLE regional_users (
    user_id    UUID NOT NULL,
    region     VARCHAR(16) NOT NULL CHECK (region IN ('IN', 'EU', 'US')),
    email      VARCHAR(255) NOT NULL,
    kyc_doc    JSONB,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (region, user_id)
) PARTITION BY LIST (region);

-- In Distributed SQL (CockroachDB), partitions are pinned to regional survival zones:
-- PARTITION p_in VALUES IN ('IN') -> leaseholder & replicas pinned to ap-south-1
-- PARTITION p_eu VALUES IN ('EU') -> leaseholder & replicas pinned to eu-central-1
```

## 6. Conflict Resolution in Multi-Primary / Active-Active Systems
When two regions accept concurrent writes to the same record before replication catches up:
1. **Home-Region Ownership (Best for relational data):** Every user/tenant has a `home_region`. Writes for that user are routed (via GeoDNS / API gateway) solely to their home region—eliminating conflicts by design.
2. **Last-Write-Wins (LWW):** Attach a Hybrid Logical Clock (HLC) or UTC timestamp; highest timestamp wins. *Danger:* Silent lost updates if clocks skew!
3. **CRDTs (Conflict-Free Replicated Data Types):** Algebraic structures (G-Counters, OR-Sets) used in Redis Enterprise / Riak where merges are mathematically associative and commutative.
4. **Domain-Specific Merge:** E.g., shopping cart union (`merge(cartA, cartB)`), or flagging a manual conflict resolution record for financial ledgers.

## 7. Regional Failover & Global Traffic Management
- **DNS / Global Accelerator:** AWS Route 53 latency-based routing or Anycast (AWS Global Accelerator / Cloudflare) routes Indian clients to `ap-south-1`, European clients to `eu-central-1`.
- **Failover Protocol (Active-Passive):**
  1. Health checks detect primary region outage (`us-east-1` unreachable for > 60s).
  2. Verify replication offset (`pg_last_wal_receive_lsn()`) on `eu-central-1` standby.
  3. Promote standby (`pg_ctl promote` / Aurora Global DB failover) — **beware split-brain** if old primary recovers; fence old primary's DNS & security groups first.
  4. Update Route 53 DNS (keep TTL ≤ 30s) or Global Accelerator endpoints.

## 8. Common Mistakes & Best Practices
- **Mistake:** Enabling multi-primary synchronous replication across continents and wondering why checkout APIs take 600 ms (3 round trips of distributed locks/2PC).
- **Mistake:** Routing writes to a local region while keeping auto-increment `BIGSERIAL` sequences without offsets—causing immediate Primary Key collisions. **Best practice:** Always use **UUIDv7** (time-ordered) or **Snowflake IDs** (embedding `region_id` bits) in multi-region systems.

## 9. Interview Questions & Exercises
1. **Q:** An Indian fintech app must store all payment records inside India (RBI localization) while serving low-latency reads to global travel admins. What architecture do you propose?  
   **A:** Primary PostgreSQL cluster in `ap-south-1` (Mumbai) storing all raw PII and payment ledgers; stream anonymized/tokenized reporting views via Kafka/CDC to analytical read-replicas or ClickHouse in `eu-central-1`/`us-east-1` without copying raw Indian citizen PII abroad.
2. **Q:** Why is `LWW` (Last-Write-Wins) dangerous with standard OS `System.currentTimeMillis()`?  
   **A:** NTP clock drift between two servers can cause a newer logical write from Server B (whose clock is 50 ms behind) to be silently overwritten by an older write from Server A.

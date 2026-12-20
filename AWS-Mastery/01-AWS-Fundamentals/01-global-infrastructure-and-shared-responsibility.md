# 01. Global Infrastructure & The Shared Responsibility Model

## 1. The Problem
When deploying a Spring Boot service and PostgreSQL database, you must decide *where* they physically run, how to survive an entire data-center power or fiber cut without manual intervention, how to avoid surprising cross-zone network charges, and where AWS's operational responsibility ends and yours begins.

---

## 2. Regions, Availability Zones, and Edge Locations

### How It Works
- **Region (e.g., `ap-south-1` Mumbai, `us-east-1` N. Virginia, `eu-central-1` Frankfurt):** An isolated geographic area containing multiple independent Availability Zones. Resources do **not** replicate automatically across regions—choosing a region determines user latency, regulatory compliance (GDPR, India DPDP/RBI localization), service availability, and pricing.
- **Availability Zone (AZ, e.g., `ap-south-1a`, `ap-south-1b`, `ap-south-1c`):** One or more physically separate data centers inside a Region with independent power, cooling, and flood plains, linked by ultra-low-latency private fiber (< 1–2 ms RTT, under ~100 km apart).
- **Edge Locations (Points of Presence / PoPs):** Hundreds of globally distributed caching/routing nodes used by **CloudFront (CDN)**, **Route 53 (DNS)**, and **AWS Global Accelerator** to terminate TLS and serve cached bytes close to end users.

```mermaid
flowchart TB
    User["End User (Bengaluru)"] -->|"~15ms TLS + Cache"| Edge["Edge Location (Chennai/Mumbai PoP)\nCloudFront / Route 53"]
    Edge -->|"Origin Fetch over AWS Backbone"| ALB["Application Load Balancer\n(Region: ap-south-1)"]
    subgraph Region["AWS Region: ap-south-1 (Mumbai)"]
        subgraph AZ1["AZ: ap-south-1a (Data Center 1)"]
            ECS1["Spring Boot ECS Task 1"]
            RDS_P[("RDS PostgreSQL Primary")]
        end
        subgraph AZ2["AZ: ap-south-1b (Data Center 2)"]
            ECS2["Spring Boot ECS Task 2"]
            RDS_S[("RDS Synchronous Standby")]
        end
        ALB --> ECS1
        ALB --> ECS2
        ECS1 --> RDS_P
        ECS2 --> RDS_P
        RDS_P <-->|"Sync Replication (~1-2ms RTT)"| RDS_S
    end
```

### Critical Production Nuance: Account-Random AZ Mapping
`ap-south-1a` in **your** AWS account may map to a completely different physical data center than `ap-south-1a` in your colleague's AWS account (AWS randomizes AZ letter mappings per account to balance load). When sharing resources across accounts, use the underlying **AZ ID** (e.g., `aps1-az1`), not the AZ name.

---

## 3. Architectural Decisions: Single-AZ vs Multi-AZ vs Multi-Region

| Dimension | Single-AZ | Multi-AZ (Same Region) | Multi-Region |
|---|---|---|---|
| **Survives** | Process crash only | Whole data-center power/network outage | Entire geographic region outage (disaster) |
| **Replication Latency** | N/A | ~1–2 ms (supports synchronous DB writes!) | 80–200 ms (forces async DB replication or heavy consensus penalty) |
| **Cross-Boundary Data Cost** | Free inside same AZ | **~$0.01/GB each way** across AZs (`$0.02/GB` round-trip!) | **~$0.02–$0.09/GB** egress |
| **When to Use** | Dev/test sandboxes, ephemeral batch workers | **Default baseline for all production Spring Boot + RDS apps** | Strict regional RPO/RTO requirements, global low-latency read/home-pinning |
| **When NOT to Use** | Any customer-facing production SLA | Never skimp on Multi-AZ for prod RDS unless downtime is acceptable | Do NOT add Active-Active Multi-Region prematurely—it 5x–10x complexity |

### Hidden Cost & Latency Trap for Java Microservices
Because cross-AZ traffic inside the same Region costs **~$0.01/GB out + $0.01/GB in**:
- If a high-throughput **Kafka / MSK cluster** or **Redis cluster** talks noisily across 3 AZs (`App in AZ-a -> Redis in AZ-b -> Kafka in AZ-c`), cross-AZ data transfer can exceed the compute bill!
- **Optimization:** Use **AZ-affinity / topology-aware routing** (e.g., ALB cross-zone trade-offs, ElastiCache local-AZ read replicas, Kafka `rack.awareness` / `client.rack` consumer fetch from local AZ replica).

---

## 4. The Shared Responsibility Model (For Java Backend Teams)

AWS secures **OF the cloud** (physical concrete, hardware, hypervisors, network cabling). **You** secure **IN the cloud**—and how much you own depends heavily on the compute/data abstraction you choose:

| Layer | Self-Managed EC2 | ECS Fargate + RDS PostgreSQL | Lambda + DynamoDB + S3 |
|---|---|---|---|
| Physical security, Hypervisor, Host Network | AWS | AWS | AWS |
| Host OS patching (Linux kernel, CVEs) | **YOU** | AWS | AWS |
| Docker daemon / Container runtime | **YOU** | AWS | AWS |
| JVM Base Image (`eclipse-temurin:21-jre-alpine`), OS libs | **YOU** | **YOU** | AWS (for managed Java runtime; YOU if custom container) |
| Spring Boot dependencies (`pom.xml` CVEs), JWT validation, SQLi | **YOU** | **YOU** | **YOU** |
| IAM least privilege, Security Groups, KMS / TLS config, S3 Bucket Policy | **YOU** | **YOU** | **YOU** |
| Database engine patching, backups, Multi-AZ failover | **YOU** (if PG on EC2) | AWS (RDS) — **YOU** still own schema, indexes, slow queries, and SG rules! | AWS |

### Failure Scenario: Misunderstanding Shared Responsibility
- **Scenario:** A team uses RDS PostgreSQL and assumes AWS automatically blocks public internet access and encrypts backups. Someone configures the RDS subnet as public (`publicly_accessible = true`) with Security Group `0.0.0.0/0` on port `5432` for "quick testing" from their laptop. Automated scanners find and brute-force/exfiltrate the database within minutes.
- **Root Cause:** AWS secured the RDS host OS, **you** left the door open (`Security Group` + `publicly_accessible` = Customer responsibility).

---

## 5. Official References
- [AWS Global Infrastructure](https://aws.amazon.com/about-aws/global-infrastructure/)
- [AWS Shared Responsibility Model](https://aws.amazon.com/compliance/shared-responsibility-model/)

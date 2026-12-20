# 02. Security Groups, NACLs, VPC Endpoints & Private Connectivity

## 1. The Problem
Without tight virtual firewalls, a single compromised web container could probe internal admin ports, and pulling large Spring Boot Docker images from ECR or shipping gigabytes to S3 through a NAT Gateway triggers huge `$0.045/GB` data-processing bills.

---

## 2. Security Groups vs Network ACLs (NACLs)

| Dimension | Security Group (SG) | Network ACL (NACL) |
|---|---|---|
| **Scope** | Applied to **individual ENIs / resources** (ALB, ECS Task, RDS) | Applied to an entire **Subnet** |
| **Statefulness** | **Stateful:** Allowing inbound port `8080` automatically allows the outbound HTTP response! | **Stateless:** You must explicitly allow BOTH inbound AND outbound (including ephemeral ports `1024–65535`!) |
| **Rules** | **Allow-only** (default deny) | **Allow AND Explicit Deny** (evaluated in ascending rule number order) |
| **SG Referencing** | ✅ Can reference *another Security Group ID*! | ❌ CIDR IP ranges only |
| **Production Usage** | **Your primary firewall for every tier** | Leave default allow-all unless blocking specific abusive IP ranges at subnet edge |

### Best Practice: Security Group Chaining (Never Hardcode Internal IPs!)
```text
[ Internet 0.0.0.0/0:443 ] ---> [ alb-sg ] ---> [ spring-app-sg:8080 (Source = alb-sg ONLY!) ] ---> [ rds-sg:5432 (Source = spring-app-sg ONLY!) ]
```
By setting `rds-sg` inbound rule to **`TCP 5432 from Source: sg-spring-app`** (not `10.30.0.0/16`), even if ECS scales from 2 tasks to 200 tasks across dynamic private IPs, RDS accepts *only* containers wearing `spring-app-sg`!

> **NACL Trap:** If you customize a NACL to allow inbound `443` and outbound `443` only, **every response breaks**! Client responses go back to random client **ephemeral ports (`1024–65535`)**, which a stateless NACL drops unless explicitly allowed outbound.

---

## 3. VPC Endpoints (Save Money + Keep Traffic Off the Internet)

When a Spring Boot container in a private subnet calls `s3Client.putObject()` or pulls a Docker image from ECR, without a VPC Endpoint that traffic goes out via NAT Gateway (`$0.045/GB`) onto AWS's public endpoints!

| Endpoint Type | Services Supported | Pricing | How It Works |
|---|---|---|---|
| **Gateway Endpoint** | **Amazon S3** & **DynamoDB** ONLY | **$0.00 (COMPLETELY FREE!)** | Injects a prefix-list route directly into your Private Subnet Route Table |
| **Interface Endpoint (AWS PrivateLink)** | **ECR** (`ecr.api` + `ecr.dkr`), **Secrets Manager**, **CloudWatch Logs**, **SQS**, **SNS**, **STS**, **KMS** | `~$7.20/mo per AZ` + `$0.01/GB` | Drops an ENI with a private IP (`10.30.10.x`) into your subnet and overrides private DNS |

### Cost Math: When Does an Interface Endpoint Pay for Itself?
- Pulling 500 GB/month of ECR images + shipping 500 GB/month of CloudWatch Logs through a NAT Gateway costs `1,000 GB × $0.045 = $45/mo`. An Interface Endpoint (2 AZs) costs `~$14.40/mo + $10 = $24.40/mo`—saving money *and* removing NAT bottleneck!
- **Always attach the S3 Gateway Endpoint** on Day 1—it is **100% free** and note that **ECR stores Docker image layers in S3**, so pulling ECR images privately requires `ecr.api` + `ecr.dkr` Interface Endpoints **PLUS** the free **S3 Gateway Endpoint**!

---

## 4. Private Connectivity Between Services & VPCs

| Option | Use Case | Notes |
|---|---|---|
| **VPC Peering** | Connect 2–5 VPCs cleanly (e.g. App VPC <-> Shared Monitoring VPC) | **Non-transitive** (`A-B` and `B-C` does not connect `A-C`); no overlapping CIDRs |
| **AWS Transit Gateway (TGW)** | Hub-and-spoke across **10–500 VPCs** + on-prem VPN / Direct Connect | Transitive routing; `$0.05/hr` per VPC attachment (~$36/mo each) |
| **AWS PrivateLink** | Expose *one specific service* (NLB) privately to another VPC/customer account | **Works even if VPC CIDRs overlap!** Unidirectional client -> provider |

---

## 5. Failure Scenarios & Interview Perspective
- **Scenario — S3 Gateway Endpoint fails with `AccessDenied`:** An S3 Bucket Policy with `"Condition": {"IpAddress": {"aws:SourceIp": "<NAT_EIP>"}}` breaks as soon as you add an S3 Gateway Endpoint, because traffic now arrives from private VPC IPs (`10.30.x.x`), not the NAT EIP! Fix: condition on **`aws:SourceVpc`** or **`aws:SourceVpce`** instead of `aws:SourceIp`.
- **Interview Q:** *Why does pulling an ECR image in an isolated private subnet (no NAT) fail even after creating `ecr.api` and `ecr.dkr` Interface Endpoints?*
  - **A:** Because ECR image manifest calls hit `ecr.api`/`ecr.dkr`, while the actual Docker layer blobs are downloaded from **Amazon S3**—you also need the free **S3 Gateway Endpoint**!

---

## 6. Official References
- [Security Groups vs Network ACLs](https://docs.aws.amazon.com/vpc/latest/userguide/VPC_Security.html)
- [Gateway & Interface VPC Endpoints](https://docs.aws.amazon.com/vpc/latest/privatelink/vpc-endpoints.html)

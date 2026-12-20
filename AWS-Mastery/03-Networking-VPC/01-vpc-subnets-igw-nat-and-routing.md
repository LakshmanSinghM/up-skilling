# 01. VPC Architecture, Subnets, IGW, NAT Gateway & Route Tables

## 1. The Problem
In local Docker Compose, services sit on a single bridge network. On AWS, placing Spring Boot containers and RDS PostgreSQL directly on public IPs exposes port `5432`, Actuator endpoints, and SSH/container ports to automated internet scanners. Conversely, putting containers into private subnets with zero outbound path prevents them from pulling ECR Docker images, calling Stripe/SendGrid APIs, or fetching Secrets Manager values!

## 2. Why AWS Provides VPC
**Amazon VPC (Virtual Private Cloud)** is your logically isolated private software-defined network inside an AWS Region—giving you complete control over IP ranges (CIDR), subnet isolation, routing, and firewall boundaries.

---

## 3. Production 3-Tier Multi-AZ VPC Architecture

Never overlap VPC CIDRs across environments (`dev`: `10.10.0.0/16`, `staging`: `10.20.0.0/16`, `prod`: `10.30.0.0/16`) so you can peer or connect them via VPN/Transit Gateway later without IP conflicts!

```mermaid
flowchart TB
    Internet["Public Internet\n(Client Browser / Mobile)"] <-->|"0.0.0.0/0"| IGW["Internet Gateway (IGW)"]
    subgraph VPC["Production VPC (10.30.0.0/16 — ap-south-1)"]
        subgraph Pub["Public Subnets (AZ-a & AZ-b)\nRoute: 0.0.0.0/0 -> IGW"]
            ALB["Application Load Balancer\n(Public IPs)"]
            NAT["NAT Gateway\n(Elastic IP in AZ-a)"]
        end
        subgraph PrivApp["Private App Subnets (AZ-a & AZ-b)\nRoute: 0.0.0.0/0 -> NAT GW | S3/DDB -> GW Endpoint"]
            ECS1["Spring Boot ECS Task (AZ-a)\n10.30.10.15"]
            ECS2["Spring Boot ECS Task (AZ-b)\n10.30.11.22"]
        end
        subgraph IsoDB["Isolated DB Subnets (AZ-a & AZ-b)\nRoute: Local VPC ONLY (No IGW, No NAT!)"]
            RDS_P[("RDS PostgreSQL Primary\n10.30.20.10:5432")]
            RDS_S[("RDS Standby\n10.30.21.10:5432")]
            Redis[("ElastiCache Redis\n10.30.20.50:6379")]
        end
    end
    IGW <--> ALB
    ALB -->|"Private VPC ENI"| ECS1
    ALB -->|"Private VPC ENI"| ECS2
    ECS1 -->|"Outbound Stripe API"| NAT --> IGW
    ECS1 --> RDS_P
    ECS2 --> RDS_P
    ECS1 --> Redis
    RDS_P <--> RDS_S
```

### Understanding the 3 Subnet Tiers & Route Tables
1. **Public Subnets (`10.30.0.0/24`, `10.30.1.0/24`):** A subnet is "public" *solely* because its **Route Table** has `0.0.0.0/0 -> Internet Gateway (igw-...)`. Only **ALBs**, **NAT Gateways**, and optional **Bastion/Jump hosts** live here.
2. **Private App Subnets (`10.30.10.0/23`, `10.30.12.0/23` — larger `/23` = 510 IPs for ECS Fargate ENIs!):** Route table points `0.0.0.0/0 -> NAT Gateway`. **All Spring Boot ECS tasks / EC2 instances run here.** Internet callers cannot initiate inbound connections directly to them!
3. **Isolated Data Subnets (`10.30.20.0/24`, `10.30.21.0/24`):** Route table has **only `10.30.0.0/16 -> local`** (no IGW, no NAT!). **RDS PostgreSQL and ElastiCache Redis live here**—physically unreachable from the internet even if someone misconfigured a Security Group.

> **AWS Subnet Reserved IPs:** AWS reserves **5 IPs** in every subnet (`.0` network, `.1` VPC router, `.2` DNS, `.3` future, `.255` broadcast)—a `/28` (16 IPs) yields only 11 usable IPs, which quickly exhausts during ECS rolling deployments (`2x` tasks temporarily!). Always size App Subnets generously (`/22` or `/23`).

---

## 4. Request Flow: Internet -> Private Spring Boot -> RDS -> Stripe

1. User hits `https://api.myapp.com` -> Route 53 resolves to ALB public IP in Public Subnet.
2. **IGW** performs 1:1 NAT between ALB's public IP and its private VPC IP (`10.30.0.10`) and forwards packet to ALB.
3. ALB terminates **TLS 1.3** (ACM cert), validates WAF rules, and opens a connection over the private VPC backbone to Spring Boot ECS Task (`10.30.10.15:8080`).
4. Spring Boot queries **RDS PostgreSQL (`10.30.20.10:5432`)** and **ElastiCache Redis (`10.30.20.50:6379`)** directly over `local` VPC routes (< 1 ms).
5. Spring Boot calls `https://api.stripe.com`: packet follows `0.0.0.0/0 -> NAT Gateway`, which translates source IP `10.30.10.15` to the NAT Gateway's static **Elastic IP** (which you can whitelist with banking partners!) and exits via IGW.

---

## 5. NAT Gateway: HA vs Cost Trade-Off & Failure Scenarios

| Setup | Availability | Monthly Base Cost (Idle!) | When to Use |
|---|---|---|---|
| **No NAT (VPC Endpoints only)** | High | **`$0`** (if no external internet APIs needed!) | Internal-only services talking only to S3, ECR, Secrets Manager, CloudWatch |
| **Single NAT Gateway (1 AZ)** | Single point of failure if that AZ goes down | `~$32/mo` + `$0.045/GB` | Dev/staging, or non-critical outbound APIs on tight budgets |
| **One NAT Gateway per AZ (2–3 AZs)** | Survives full AZ failure + saves cross-AZ NAT fees | `~$65–$96/mo` + `$0.045/GB` | **Production apps making critical outbound webhook/payment calls** |

### Common Failure Scenarios
1. **ECS Task stuck in `PENDING` -> `ResourceInitializationError: unable to pull secrets or registry auth`:**
   - **Root Cause:** Container lives in a Private Subnet *without* a route to a working NAT Gateway (or without ECR/S3/SecretsManager VPC Endpoints), OR the subnet ran out of free IPs!
2. **NAT Gateway `ErrorPortAllocation` drops:**
   - **Root Cause:** Opening > 55,000 simultaneous connections to the exact same destination IP:port from behind 1 NAT Elastic IP (SNAT port exhaustion). Attach additional Elastic IPs to the NAT Gateway or pool HTTP connections properly in Java!

---

## 6. Terraform Baseline (3-Tier VPC Layout)

```hcl
resource "aws_vpc" "main" {
  cidr_block           = "10.30.0.0/16"
  enable_dns_hostnames = true # MANDATORY for RDS endpoints & Interface VPC Endpoints!
  enable_dns_support   = true
  tags = { Name = "prod-vpc", Environment = "prod" }
}
```
> **Critical Gotcha:** Leaving `enable_dns_hostnames = false` breaks PrivateLink Interface Endpoints and RDS private DNS resolution inside the VPC!

---

## 7. Official References
- [Amazon VPC User Guide](https://docs.aws.amazon.com/vpc/latest/userguide/what-is-amazon-vpc.html)
- [NAT Gateways](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html)

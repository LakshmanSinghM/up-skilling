# Module 03: Networking & VPC Architecture

## Engineering Objective
Design a secure, production-grade 3-tier AWS VPC from scratch—keeping Spring Boot containers and RDS PostgreSQL completely off the public internet while allowing controlled ingress through ALBs and cost-optimized egress via NAT Gateways and VPC Endpoints.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-vpc-subnets-igw-nat-and-routing.md](./01-vpc-subnets-igw-nat-and-routing.md) | VPC CIDR planning, Public/Private/Isolated DB subnets, IGW, NAT Gateway, Route Tables, End-to-End Request Lifecycle |
| [02-security-groups-nacls-and-vpc-endpoints.md](./02-security-groups-nacls-and-vpc-endpoints.md) | Stateful Security Groups (SG-to-SG rules) vs Stateless NACLs, Gateway vs Interface VPC Endpoints, VPC Peering vs Transit Gateway vs PrivateLink |
| [03-route53-alb-nlb-and-acm.md](./03-route53-alb-nlb-and-acm.md) | Route 53 Alias/Routing policies, ALB vs NLB, ACM TLS 1.3, Spring Boot health checks & graceful deregistration, Hands-On Assignment & Knowledge Check |

---

## Prerequisites
- [Module 01 — AWS Fundamentals](../01-AWS-Fundamentals/README.md) & [Module 02 — Security & Secrets](../02-IAM-Security/README.md).

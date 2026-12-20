# Module 01: AWS Fundamentals

## Engineering Objective
Build an operational foundation in AWS infrastructure, identity boundaries, credential lifecycles, and programmatic Java access so you never ship hardcoded AWS access keys, misunderstand `AccessDenied` errors, or run production workloads inside a single AWS account.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-global-infrastructure-and-shared-responsibility.md](./01-global-infrastructure-and-shared-responsibility.md) | Regions, AZs, Edge Locations, Multi-AZ vs Multi-Region trade-offs, Shared Responsibility across EC2 / Fargate / RDS / Lambda |
| [02-iam-users-roles-and-policy-evaluation.md](./02-iam-users-roles-and-policy-evaluation.md) | Users vs Groups vs Roles, JSON Policy anatomy, Policy Evaluation Engine (`Explicit Deny -> Allow -> Implicit Deny`), Spring Boot IAM patterns |
| [03-sts-temporary-credentials-and-roles.md](./03-sts-temporary-credentials-and-roles.md) | AWS STS (`AssumeRole`), Static Keys vs Temporary Credentials, EC2 IMDSv2, **ECS Task Role vs Task Execution Role**, GitHub OIDC |
| [04-aws-cli-and-java-sdk-v2.md](./04-aws-cli-and-java-sdk-v2.md) | AWS CLI v2 workflows, **AWS SDK for Java v2** (`DefaultCredentialsProvider`, HTTP clients, retries/timeouts), Spring Boot 3 integration & LocalStack |
| [05-organizations-accounts-and-cost-control.md](./05-organizations-accounts-and-cost-control.md) | AWS Organizations, Multi-account isolation (Dev/Staging/Prod), SCPs, Budgets, Data Transfer & NAT Gateway cost traps, **Hands-On Assignment & Knowledge Check** |

---

## Prerequisites
- Java 17+, Spring Boot 3.x, Maven, Docker (already in your background).
- Optional for local labs: AWS CLI v2 + Docker Desktop (for LocalStack) or a personal AWS sandbox account with MFA enabled.

# Module 02: Security & Secrets Management

## Engineering Objective
Eliminate hardcoded database passwords, JWT signing keys, and third-party API secrets from Git, Docker images, and ECS environment variables—while securing Spring Boot edge endpoints with KMS encryption, AWS WAF, Shield, and Cognito/OAuth2.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-secrets-manager-and-parameter-store.md](./01-secrets-manager-and-parameter-store.md) | Secrets Manager vs SSM Parameter Store, automatic RDS rotation + HikariCP zero-downtime reload, Spring Cloud AWS 3.x & Java SDK v2 caching |
| [02-kms-and-encryption.md](./02-kms-and-encryption.md) | AWS KMS envelope encryption (`GenerateDataKey`), CMKs vs AWS Managed Keys, S3 Bucket Keys cost saver, TLS at rest & in transit |
| [03-waf-shield-and-cognito.md](./03-waf-shield-and-cognito.md) | AWS WAF rate-based & SQLi rules on ALB/CloudFront, Shield Standard vs Advanced, Amazon Cognito + Spring Security Resource Server (`JwtDecoder`), Hands-On Assignment & Knowledge Check |

---

## Prerequisites
- [Module 01 — AWS Fundamentals](../01-AWS-Fundamentals/README.md) (IAM Policy Evaluation, ECS Task Roles vs Task Execution Roles, AWS SDK for Java v2).

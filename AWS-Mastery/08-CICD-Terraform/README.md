# Module 08: CI/CD & Terraform (Infrastructure as Code)

## Engineering Objective
Provision reproducible AWS infrastructure with modular **Terraform** (never ClickOps in prod) and automate end-to-end Spring Boot deployments via **GitHub Actions OIDC -> Docker -> ECR -> ECS Fargate** with health checks and automated rollbacks.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-terraform-production-patterns.md](./01-terraform-production-patterns.md) | Terraform remote S3 state & locking, directory isolation (`dev`/`prod`), CloudFormation/CDK comparison, **Production Terraform for ECR + ECS Fargate Service + IAM + CloudWatch** |
| [02-github-actions-oidc-ecr-ecs-pipeline.md](./02-github-actions-oidc-ecr-ecs-pipeline.md) | Complete **GitHub Actions OIDC -> Maven -> Docker -> ECR -> ECS** YAML workflow, Blue/Green (CodeDeploy) vs Rolling Circuit Breaker, Rollbacks, Assignment & Knowledge Check |

---

## Prerequisites
- [Module 01](../01-AWS-Fundamentals/README.md) (OIDC Trust Policies), [Module 03](../03-Networking-VPC/README.md), [Module 04](../04-Compute-Deployment/README.md).

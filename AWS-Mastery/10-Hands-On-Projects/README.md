# Module 10: Progressive Hands-On Projects

Four step-by-step projects taking you from a single-instance Spring Boot + Nginx + PostgreSQL deployment to a millions-of-users Multi-AZ microservices architecture with automated CI/CD.

---

## Projects

| Project | Difficulty | Stack & AWS Services |
|---|---|---|
| [01-spring-boot-ec2-nginx-postgres.md](./01-spring-boot-ec2-nginx-postgres.md) | Foundation | Docker, EC2 (`t4g.small`), IAM IMDSv2, Security Groups, Nginx + Certbot HTTPS, RDS PostgreSQL |
| [02-microservices-ecs-fargate-ecosystem.md](./02-microservices-ecs-fargate-ecosystem.md) | Intermediate / Prod | ALB, 2 Spring Boot Services, ECS Fargate, ECR, RDS PG + RDS Proxy, ElastiCache Redis, SQS, S3, Secrets Manager, CloudWatch |
| [03-cicd-github-actions-ecr-ecs.md](./03-cicd-github-actions-ecr-ecs.md) | Production Ops | GitHub Actions OIDC, Maven, Docker, ECR immutable tags, ECS Deploy, Env Configs, Automated Rollback |
| [04-high-scale-millions-of-users-design.md](./04-high-scale-millions-of-users-design.md) | Staff / Scale | 10M Users Capacity Math, CloudFront + WAF, Redis L2 + Caffeine L1, Aurora + Replicas, SQS/Kafka, FinOps |

> **Cost Reminder:** Tear down EC2, NAT Gateways, ALBs, and RDS instances (`terraform destroy`) immediately after verifying each project!

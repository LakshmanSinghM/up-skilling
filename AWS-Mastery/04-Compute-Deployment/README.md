# Module 04: Compute & Container Deployment

## Engineering Objective
Choose the right AWS compute runtime (**EC2 vs ECS Fargate vs EKS vs Lambda**) and master deploying Dockerized Spring Boot 3 microservices onto **Amazon ECR + ECS Fargate** with zero-downtime rolling/blue-green deployments, service discovery, and auto scaling.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-ec2-asg-and-compute-selection.md](./01-ec2-asg-and-compute-selection.md) | EC2 instance families (Graviton `t4g`/`m7g`), AMIs, Launch Templates, Auto Scaling Groups, **EC2 vs Fargate vs EKS vs Lambda** |
| [02-docker-ecr-and-ecs-fargate.md](./02-docker-ecr-and-ecs-fargate.md) | Multi-stage Spring Boot Dockerfile, ECR immutable tags, ECS Task Definitions + JVM memory sizing, ECS Services, Service Connect, Rolling & Blue/Green deploys, Auto Scaling |
| [03-eks-lambda-and-api-gateway.md](./03-eks-lambda-and-api-gateway.md) | When to pick EKS vs ECS, Java on AWS Lambda (SnapStart, `UrlConnectionHttpClient`, cold starts), API Gateway HTTP vs REST APIs, Assignment & Knowledge Check |

---

## Prerequisites
- [Module 01](../01-AWS-Fundamentals/README.md) (Task Role vs Execution Role), [Module 03](../03-Networking-VPC/README.md) (VPC Private Subnets & ALB).

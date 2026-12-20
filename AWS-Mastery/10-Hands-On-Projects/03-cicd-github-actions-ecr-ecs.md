# Project 3: Automated CI/CD Pipeline (GitHub Actions OIDC -> ECR -> ECS + Rollback)

## Objective
Automate Project 2 deployments so pushing to `main` runs unit/integration tests, builds a layered Spring Boot Docker image, scans & pushes to ECR via keyless OIDC, rolls out to ECS with zero dropped requests, and automatically rolls back broken builds.

---

## Components to Build

1. **GitHub OIDC Provider + Deploy IAM Role (Terraform):**
   ```hcl
   resource "aws_iam_openid_connect_provider" "github" {
     url             = "https://token.actions.githubusercontent.com"
     client_id_list  = ["sts.amazonaws.com"]
   }
   ```
   Trust policy locks `sub` strictly to `"repo:<org>/<repo>:environment:production"` (or `:ref:refs/heads/main`) so forks/PRs **cannot** assume the deploy role!
2. **Environment-Specific Config Strategy:**
   - Single immutable Docker image (`git-<sha>`) promoted across `staging` -> `prod`.
   - Difference between environments lives strictly in `SPRING_PROFILES_ACTIVE=staging|prod` + environment-scoped SSM/Secrets Manager paths (`/config/order-service/${env}/`).
3. **Failure & Rollback Drill:**
   - Enable `deployment_circuit_breaker { enable = true, rollback = true }` on the ECS Service.
   - Intentionally push a broken commit that returns `503` on `/actuator/health/readiness` (e.g., invalid DB port in test branch).
   - Observe GitHub Actions `wait-for-service-stability` fail the workflow while ECS **automatically rolls back** to the previous healthy Task Definition revision with **zero downtime** for live users!

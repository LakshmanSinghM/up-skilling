# 01. Production Terraform Patterns for AWS Microservices

## 1. The Problem
Provisioning VPCs, Security Groups, IAM Roles, and ECS Services manually in the AWS Console ("ClickOps") makes staging diverge from production, leaves zero audit trail in Git, and turns disaster recovery in a new region into days of guesswork.

## 2. Terraform vs CloudFormation vs AWS CDK
- **Terraform (Industry Standard for Multi-Team Backend/DevOps):** Clean HCL syntax, strong state-diff plans (`terraform plan`), huge provider ecosystem (AWS + GitHub + Datadog + Cloudflare).
- **AWS CloudFormation:** Native AWS YAML/JSON (no external state bucket needed, verbose).
- **AWS CDK:** Write infra in TypeScript/Java (compiles to CloudFormation)—great if devs prefer imperative code, but adds abstraction layers when debugging drift.

---

## 3. Non-Negotiable Terraform Production Rules
1. **Remote Encrypted State + Locking:** Never commit `terraform.tfstate` (contains sensitive outputs!) or keep it on your laptop. Store it in a versioned, KMS-encrypted **S3 bucket** with state locking (`use_lockfile = true` in Terraform 1.10+ using native S3 `.tflock`, or `dynamodb_table` in older Terraform).
2. **Separate State Files Per Environment (`envs/dev/`, `envs/prod/`):** Never manage `dev` and `prod` in the same state file—prefer directory isolation over Terraform workspaces for critical infra so `prod` uses an isolated AWS account + role.
3. **Always run `terraform plan` in PRs, `terraform apply` only on merged `main`** (never blindly `-auto-approve` in prod without review!).
4. **`lifecycle { ignore_changes = [task_definition, desired_count] }` on ECS Services:** Let **GitHub Actions CI/CD** deploy new app image versions (`task_definition`) and **Auto Scaling** adjust `desired_count`, rather than letting Terraform overwrite live deployments back to an old task revision!

---

## 4. Production-Ready Terraform Example (ECR + IAM + ECS Fargate Service)

```hcl
terraform {
  required_version = ">= 1.10"
  backend "s3" {
    bucket       = "mycompany-prod-terraform-state"
    key          = "services/order-service/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true # Native S3 locking (Terraform 1.10+)
  }
}

provider "aws" {
  region = "ap-south-1"
  default_tags {
    tags = {
      Environment = "prod"
      Service     = "order-service"
      ManagedBy   = "terraform"
    }
  }
}

# 1. Immutable ECR Repository + Cleanup Policy
resource "aws_ecr_repository" "app" {
  name                 = "order-service"
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration { scan_on_push = true }
}

resource "aws_ecr_lifecycle_policy" "cleanup" {
  repository = aws_ecr_repository.app.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 30 tagged images"
      selection    = { tagStatus = "tagged", tagPrefixList = ["git-"], countType = "imageCountMoreThan", countNumber = 30 }
      action       = { type = "expire" }
    }]
  })
}

# 2. CloudWatch Logs with Explicit 30-Day Retention (Avoid Never-Expire Bill!)
resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/prod/order-service"
  retention_in_days = 30
}

# 3. Task Execution Role (Pulls ECR + Pushes Logs) vs Task Role (App Calls S3/SQS)
data "aws_iam_policy_document" "ecs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals { type = "Service"; identifiers = ["ecs-tasks.amazonaws.com"] }
  }
}

resource "aws_iam_role" "execution" {
  name               = "order-service-exec-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

resource "aws_iam_role_policy_attachment" "execution_default" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "task" {
  name               = "order-service-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

# 4. ECS Fargate Service with Circuit Breaker Auto-Rollback
resource "aws_ecs_service" "app" {
  name                              = "order-service"
  cluster                           = var.ecs_cluster_id
  task_definition                   = var.initial_task_definition_arn
  desired_count                     = 2
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 60

  deployment_circuit_breaker {
    enable   = true
    rollback = true # Auto-reverts if new Spring Boot containers fail ALB health checks!
  }

  network_configuration {
    subnets          = var.private_app_subnet_ids
    security_groups  = [var.app_security_group_id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = var.alb_target_group_arn
    container_name   = "order-service"
    container_port   = 8080
  }

  lifecycle {
    ignore_changes = [task_definition, desired_count] # Managed by CI/CD & Auto Scaling
  }
}
```

---

## 5. Official References
- [Terraform AWS Provider Docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [Terraform S3 Backend Locking](https://developer.hashicorp.com/terraform/language/backend/s3)

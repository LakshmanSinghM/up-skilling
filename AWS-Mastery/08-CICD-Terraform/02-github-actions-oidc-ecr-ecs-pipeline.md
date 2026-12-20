# 02. GitHub Actions OIDC -> ECR -> ECS Deployment Pipeline

## 1. The Problem
Pasting static `AWS_ACCESS_KEY_ID` secrets into GitHub Repository Settings creates long-lived blast-radius risks, and naive `aws ecs update-service --force-new-deployment` with `:latest` tags leaves you unable to tell which commit is running or roll back cleanly.

---

## 2. Complete Production Pipeline Architecture

```mermaid
flowchart LR
    Git["Git Push (main)"] --> GHA["GitHub Actions\n(Maven Test + JUnit/Testcontainers)"]
    GHA -->|"OIDC JWT -> STS AssumeRole\n(Zero static AWS keys!)"| ECR["Amazon ECR\nPush image: git-<sha>"]
    GHA -->|"Register New Task Def Revision\n+ Deploy"| ECS["ECS Service\n(Circuit Breaker Enabled)"]
    ECS -->|"Rolling / Blue-Green"| ALB["ALB Target Group\n/actuator/health/readiness"]
    ALB -.->|"Health Check Fails"| Rollback["Auto-Rollback to Previous Task Revision"]
```

*(Note: AWS also offers **CodePipeline / CodeBuild / CodeDeploy**; most modern GitHub teams use **GitHub Actions** for build/test + ECR push, and either `aws-actions/amazon-ecs-deploy-task-definition` for rolling deploys OR **AWS CodeDeploy** for Blue/Green canary traffic shifting!)*

---

## 3. Complete `.github/workflows/deploy-prod.yml`

```yaml
name: Build, Push & Deploy to ECS

on:
  push:
    branches: [ main ]

permissions:
  id-token: write # Required for GitHub OIDC -> AWS STS!
  contents: read

env:
  AWS_REGION: ap-south-1
  ECR_REPOSITORY: order-service
  ECS_CLUSTER: prod-cluster
  ECS_SERVICE: order-service
  CONTAINER_NAME: order-service

jobs:
  build-and-deploy:
    runs-on: ubuntu-latest
    environment: production # Require manual reviewer approval in GitHub Environments!

    steps:
      - name: Checkout code
        uses: actions/checkout@v4

      - name: Set up JDK 21
        uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: '21'
          cache: maven

      - name: Run Unit & Integration Tests
        run: mvn -B verify

      - name: Configure AWS Credentials via OIDC (Zero static keys)
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: arn:aws:iam::123456789012:role/github-actions-deploy-role
          aws-region: ${{ env.AWS_REGION }}

      - name: Login to Amazon ECR
        id: login-ecr
        uses: aws-actions/amazon-ecr-login@v2

      - name: Build & Push Immutable Docker Image
        id: build-image
        env:
          ECR_REGISTRY: ${{ steps.login-ecr.outputs.registry }}
          IMAGE_TAG: git-${{ github.sha }}
        run: |
          docker build -t $ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG .
          docker push $ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG
          echo "image=$ECR_REGISTRY/$ECR_REPOSITORY:$IMAGE_TAG" >> $GITHUB_OUTPUT

      - name: Fetch Current Task Definition
        run: |
          aws ecs describe-task-definition --task-definition order-service \
            --query taskDefinition > task-def.json

      - name: Render New Image into Task Definition
        id: task-def
        uses: aws-actions/amazon-ecs-render-task-definition@v1
        with:
          task-definition: task-def.json
          container-name: ${{ env.CONTAINER_NAME }}
          image: ${{ steps.build-image.outputs.image }}

      - name: Deploy to Amazon ECS & Wait for Stability (Auto-Rollback on Failure)
        uses: aws-actions/amazon-ecs-deploy-task-definition@v2
        with:
          task-definition: ${{ steps.task-def.outputs.task-definition }}
          service: ${{ env.ECS_SERVICE }}
          cluster: ${{ env.ECS_CLUSTER }}
          wait-for-service-stability: true
```

---

## 4. Rolling vs Blue/Green & Safe Database Migrations
- **Rolling + Circuit Breaker:** Great default—new tasks boot (`maximumPercent=200`), pass `/actuator/health/readiness`, and old tasks drain (`minimumHealthyPercent=100`). If new tasks fail health checks, ECS rolls back automatically.
- **Blue/Green (CodeDeploy):** Shifts `10%` of prod traffic for 5 minutes while CloudWatch alarms watch `HTTPCode_Target_5XX_Count`; rolls back in 1 second if alarms trip.
- **Database Migration Rule (Flyway + Blue/Green):** **Never** write destructive Flyway migrations (`DROP COLUMN`, `RENAME COLUMN`) in the same deploy as app code! During rolling/blue-green deploys, *both* `v1` and `v2` Spring Boot containers run simultaneously against the same RDS PostgreSQL database—keep every schema migration **backward-compatible (Expand-and-Contract)**!

---

## 5. Module 8 Hands-On Assignment & Knowledge Check
1. **Assignment:** Create a `terraform/` folder separating `modules/ecs-service/` and `envs/prod/` with `backend "s3"`, and write the GitHub OIDC IAM Role Trust Policy (`Condition: StringLike: token.actions.githubusercontent.com:sub = repo:your-org/order-service:ref:refs/heads/main`) so feature branches *cannot* deploy to `prod`.
2. **Knowledge Check:**
   - *Why put `lifecycle { ignore_changes = [task_definition] }` in Terraform for an ECS Service?* -> Prevents subsequent `terraform apply` runs from reverting the live container image deployed by GitHub Actions.
   - *Why can't Flyway drop a renamed column in the same release that removes it from a JPA `@Entity`?* -> Old `v1` tasks still serve traffic during rolling/blue-green cutover and crash with `SQLGrammarException` if the column disappears mid-deploy!
   - *Why does GitHub OIDC beat storing `AWS_ACCESS_KEY_ID` in GitHub Secrets?* -> Credentials are minted per job, scoped to a specific repo+branch, and expire automatically within minutes.

---

## 6. Official References
- [GitHub Actions OIDC with AWS](https://docs.github.com/en/actions/security-for-github-actions/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- [ECS Deployment Circuit Breaker](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/deployment-type-ecs.html)

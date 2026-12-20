# AWS CLI v2, Spring Boot Prod Config & FinOps Cheat Sheet

## 1. Daily AWS CLI v2 Commands
```bash
# Auth & Identity check
aws sso login --profile prod-ro
aws sts get-caller-identity
aws sts decode-authorization-message --encoded-message <ciphertext>

# ECS Fargate debugging
aws ecs list-tasks --cluster prod --service-name order-service
aws ecs describe-tasks --cluster prod --tasks <task-arn> --query 'tasks[0].{Status:lastStatus,Reason:stoppedReason,Containers:containers[*].{Name:name,Exit:exitCode,Reason:reason}}'
aws ecs execute-command --cluster prod --task <task-id> --container order-service --interactive --command "/bin/sh"

# CloudWatch Logs live tail
aws logs tail /ecs/prod/order-service --follow --since 15m

# LocalStack quick check
aws --endpoint-url=http://localhost:4566 s3 ls
aws --endpoint-url=http://localhost:4566 sqs list-queues
```

---

## 2. Spring Boot 3 Production `application-prod.yml` Checklist
```yaml
server:
  port: 8080
  shutdown: graceful
  forward-headers-strategy: framework
  tomcat:
    keep-alive-timeout: 65s     # > ALB 60s idle timeout!

spring:
  lifecycle:
    timeout-per-shutdown-phase: 25s  # < ECS stopTimeout (45s)
  jpa:
    open-in-view: false              # Prevent Hikari exhaustion
  datasource:
    hikari:
      maximum-pool-size: 10
      connection-timeout: 3000
      max-lifetime: 600000           # < RDS rotation / RDS Proxy idle timeouts

management:
  endpoint:
    health:
      probes:
        enabled: true
```

---

## 3. Hidden Cost Traps Quick Guardrails
| Trap | Fix |
|---|---|
| NAT Gateway `$0.045/GB` on S3/DynamoDB | Attach **free Gateway VPC Endpoints** |
| NAT Gateway idle `$32/mo/AZ` in dev | Single NAT (or VPC Endpoints only) + `terraform destroy` unused sandboxes |
| CloudWatch Logs never expiring | Set `retention_in_days = 14` or `30` |
| KMS API bills on S3 (`SSE-KMS`) | Enable **S3 Bucket Keys** (`bucket_key_enabled = true`) |
| `gp2` EBS low IOPS + higher cost | Always use **`gp3`** |
| Idle dev/staging RDS & Fargate overnight | Auto-stop via **EventBridge Scheduler** |
| Orphaned Elastic IPs / unattached EBS | Audit weekly in Cost Explorer / Trusted Advisor |

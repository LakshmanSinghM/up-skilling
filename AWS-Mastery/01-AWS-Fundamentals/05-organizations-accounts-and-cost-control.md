# 05. AWS Organizations, Multi-Account Strategy & Cost Control

## 1. The Problem
Running `dev`, `staging`, and `prod` inside a single AWS account is a ticking bomb:
- A developer running `terraform destroy` or an unguarded cleanup script in `dev` can wipe out production RDS databases.
- API rate limits (e.g., Lambda concurrency, SES sending limits, CloudWatch Logs throughput) are shared per account—a noisy load test in `staging` can throttle `prod`!
- Blast radius from one compromised dev EC2 instance compromises production customer data.

## 2. Why AWS Provides AWS Organizations
**AWS Organizations** lets you isolate environments into completely separate **AWS Accounts** under one consolidated billing umbrella—enforcing security guardrails (**Service Control Policies / SCPs**) centrally while giving each environment hard IAM, VPC, and service-quota isolation.

---

## 3. Production Multi-Account Architecture

```mermaid
flowchart TB
    Mgmt["Management / Payer Account\n(Billing + Organizations ONLY — Zero Workloads!)"]
    Mgmt --> SecOU["Security OU\n- Log Archive Account (Immutable S3/CloudTrail)\n- Security Audit Account"]
    Mgmt --> WorkloadsOU["Workloads OU"]
    WorkloadsOU --> Dev["Dev / Sandbox Account\n(Budget Alert $20/mo)"]
    WorkloadsOU --> Staging["Staging Account\n(Mirrors Prod Topology)"]
    WorkloadsOU --> Prod["Production Account\n(Strict SCPs, Read-Only Humans, Break-Glass Role)"]
```

### Key Guardrails with SCPs (Service Control Policies)
SCPs set the **maximum possible permissions ceiling** across member accounts (they never grant permissions—they only restrict, even against an account's Root user!):
- **Region Locking SCP:** Deny all API calls outside `ap-south-1` and `us-east-1` (stops accidental or attacker-driven crypto-mining GPUs in unused regions like `sa-east-1`).
- **Protect Audit Logs SCP:** Deny deleting CloudTrail trails or S3 audit buckets even by local account Admins.
- **Deny Root User Usage SCP:** Block Root user API actions in all member accounts.

---

## 4. AWS Billing, Budgets & Hidden Cost Traps for Developers

### The 5 Biggest Surprise AWS Bills for Backend Engineers
1. **NAT Gateway Hourly + Per-GB Processing (`~$32/mo` + `$0.045/GB`):** Pulling large Docker images or writing gigabytes to S3/DynamoDB from private subnets *through* a NAT Gateway instead of a free **Gateway VPC Endpoint**!
2. **Unattached Elastic IPs & Orphaned EBS Volumes:** Stopping an EC2 instance stops compute billing, **not** EBS storage billing! Deleting a cluster without cleaning up PVCs/EBS volumes or unattached EIPs quietly leaks money forever.
3. **CloudWatch Logs Ingestion & Infinite Retention:** Logging full debug JSON payloads on every request (`$0.50/GB` ingested + default `Never Expire` retention). Always set retention (`14` or `30` days) and log at `INFO`/`WARN` in prod.
4. **Idle Multi-AZ RDS / Aurora Instances in Dev:** Running `db.r6g.large` Multi-AZ 24/7 in `dev`/`staging` when engineers work 8 hrs/day. Automate night/weekend RDS & ECS scale-to-zero in non-prod!
5. **Cross-AZ & Internet Egress Traffic:** Cross-AZ (`$0.02/GB` round-trip) and Internet Egress (`$0.09/GB`)—use CloudFront (cheaper egress + free origin fetch from S3) and keep noisy chatty services AZ-local where practical.

### Mandatory Cost Hygiene: Budgets & Tagging
Every Terraform module or manual resource should enforce baseline tags:
- `Environment`: `dev` | `staging` | `prod`
- `Service`: `order-service` | `payment-service`
- `Owner`: `backend-team`
- `ManagedBy`: `terraform`

Create a **$10 Budget Alert** immediately via AWS CLI v2 so you receive an email at 50%, 80%, and 100% forecasted spend:
```bash
aws budgets create-budget \
  --account-id 123456789012 \
  --budget '{
    "BudgetName": "sandbox-monthly-guardrail",
    "BudgetLimit": { "Amount": "10", "Unit": "USD" },
    "TimeUnit": "MONTHLY",
    "BudgetType": "COST"
  }' \
  --notifications-with-subscribers '[
    {
      "Notification": {
        "NotificationType": "FORECASTED",
        "ComparisonOperator": "GREATER_THAN",
        "Threshold": 80
      },
      "Subscribers": [
        { "SubscriptionType": "EMAIL", "Address": "you@example.com" }
      ]
    }
  ]'
```

---

## 5. Module 1 Hands-On Assignment

1. **Identity & Sandbox Setup:**
   - Enable hardware/virtual MFA on your AWS Root user and verify you do **not** have Root access keys.
   - Configure an IAM Admin or IAM Identity Center user (`aws configure sso`) and confirm `aws sts get-caller-identity` works without plaintext keys in your repo.
   - Run the `aws budgets create-budget` command above (or via Console) to set a `$10` monthly alert.
2. **Spring Boot + AWS SDK v2 + LocalStack Lab:**
   - Start `localstack` in Docker (`SERVICES=s3,sts`).
   - Create a Spring Boot 3 REST endpoint `POST /api/files` using the `S3Client` `@Bean` from File 04 (`endpointOverride=http://localhost:4566`) that uploads a small text receipt using `PutObjectRequest` and returns its ETag.
   - Verify with `aws --endpoint-url=http://localhost:4566 s3 ls s3://your-bucket`.
3. **Least-Privilege Policy Drill:**
   - Write an IAM JSON policy allowing *only* `s3:GetObject` and `s3:PutObject` inside `invoices/2026/*`, and explicitly denying non-HTTPS (`aws:SecureTransport == false`) calls.

---

## 6. Knowledge Check (Self-Verification)

1. *Why should an ECS Fargate Spring Boot service never read `AWS_ACCESS_KEY_ID` from an `.env` file?*
   - Because static keys don't auto-rotate and sit higher in `DefaultCredentialsProvider` than the ECS Task Role (`169.254.170.2`), bypassing short-lived STS tokens.
2. *In an ECS Task Definition, what breaks if you assign `s3:PutObject` to the Execution Role instead of the Task Role?*
   - ECS can pull the Docker image from ECR and push logs, **but** your Spring Boot Java code inside the container receives `AccessDenied` / missing credentials when calling S3!
3. *Why does `s3:ListBucket` fail when its policy `Resource` ends with `/*`?*
   - `s3:ListBucket` is a bucket-level operation (`arn:aws:s3:::my-bucket`), whereas object actions (`GetObject`, `PutObject`) target `arn:aws:s3:::my-bucket/*`.
4. *How does IMDSv2 mitigate SSRF credential theft on EC2?*
   - Requires a session token obtained via a `PUT` request (not a naive `GET` SSRF) and defaults hop-limit to `1` so containerized apps can't reach host metadata carelessly.
5. *Which AWS service limits what an account's own Administrator can do across `dev` and `prod`?*
   - **AWS Organizations Service Control Policies (SCPs)**.

---

## 7. Official References
- [AWS Organizations & SCPs](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps.html)
- [AWS Budgets User Guide](https://docs.aws.amazon.com/cost-management/latest/userguide/budgets-managing-costs.html)

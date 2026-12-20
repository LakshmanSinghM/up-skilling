# 02. AWS IAM: Users, Groups, Roles & Policy Evaluation

## 1. The Problem
Multiple developers, CI/CD pipelines, and 15 Spring Boot microservices all need access to specific AWS resources (S3 buckets, SQS queues, Secrets Manager, RDS). Without centralized, fine-grained identity control, teams fall back to sharing static "admin" API keys—one leaked `.env` file or compromised container gives attackers full control over the entire AWS account.

## 2. Why AWS Provides IAM
**AWS Identity and Access Management (IAM)** is AWS's centralized authentication (`Who are you?`) and authorization (`What API actions are you allowed to execute on which resources?`) control plane—global across all regions at zero additional monetary cost.

---

## 3. Core Concepts: Users vs Groups vs Roles

| Identity Type | What It Is | Credentials | Real-World Production Use |
|---|---|---|---|
| **IAM User** | Long-lived identity tied to one person or legacy machine | Password + MFA (Console) or static `AccessKey`/`SecretKey` | **Legacy / Avoid for humans & apps.** Prefer **IAM Identity Center (SSO)** for humans and **Roles** for workloads. |
| **IAM Group** | Collection of IAM Users sharing policies | None (not a principal; cannot be assumed!) | Grouping human users (`Developers`, `DevOps`, `ReadOnlyAuditors`) |
| **IAM Role** | Temporary identity **assumed** dynamically by trusted entities | **Short-lived STS tokens** (auto-rotated every few minutes/hours!) | **Mandatory for Spring Boot on EC2/ECS/Lambda, Terraform, and GitHub Actions OIDC.** |

> **Golden Rule:** Never create an IAM User with static `AKIA...` access keys for a Spring Boot app running inside AWS (EC2, ECS, EKS, Lambda). Always attach an **IAM Role**.

---

## 4. How IAM Policy Evaluation Works (Internal Engine)

When your Spring Boot service calls `s3Client.putObject(...)`, AWS evaluates **every applicable policy** simultaneously:
1. **Organization SCPs** (Service Control Policies from AWS Organizations, if enabled)
2. **Resource-Based Policies** (e.g., S3 Bucket Policy, SQS Queue Policy, KMS Key Policy)
3. **IAM Permissions Boundaries** (maximum ceiling allowed for that role)
4. **Session Policies** (optional scope-down passed during `sts:AssumeRole`)
5. **Identity-Based Policies** (attached to the User, Group, or Role)

```mermaid
flowchart TD
    Start["Incoming AWS API Call\n(e.g. s3:PutObject on arn:aws:s3:::orders-docs/*)"] --> ExplicitDeny{"Explicit DENY\nin ANY policy?"}
    ExplicitDeny -->|"Yes"| Deny1["DENY (Stops immediately!)"]
    ExplicitDeny -->|"No"| CrossAcct{"Cross-account call?"}
    CrossAcct -->|"No (Same Account)"| SameAllow{"Explicit ALLOW in\nIdentity OR Resource Policy?"}
    CrossAcct -->|"Yes"| CrossAllow{"Explicit ALLOW in BOTH\nIdentity Policy AND Resource Policy?"}
    SameAllow -->|"Yes"| Checks["Allowed by SCP + Boundary?"]
    SameAllow -->|"No"| Deny2["IMPLICIT DENY"]
    CrossAllow -->|"Yes"| Checks
    CrossAllow -->|"No"| Deny2
    Checks -->|"Yes"| Allow["ALLOW"]
    Checks -->|"No"| Deny3["IMPLICIT DENY"]
```

### Three Rules You Must Memorize
1. **Default is Implicit Deny:** Nothing is allowed unless explicitly granted.
2. **Explicit `Deny` ALWAYS wins:** Even if an Identity policy grants `"Action": "*", "Resource": "*"`, one `Deny` in an S3 Bucket Policy or Organization SCP blocks the call.
3. **Same-Account vs Cross-Account:** Within the *same* AWS account, an `Allow` in **either** the Role's Identity Policy **or** the S3 Bucket's Resource Policy works (except KMS Key Policies, which *always* require explicit delegation to IAM!). **Across different AWS accounts**, **both** the caller's Identity Policy AND the target's Resource Policy must explicitly `Allow`!

---

## 5. Production IAM Policy Anatomy & Spring Boot Example

Suppose `order-service` only needs to upload and read invoices in bucket `prod-orders-invoices-aps1` and receive messages from `orders-events-queue`.

### Least-Privilege JSON Policy (Correct)
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowInvoiceBucketObjectAccess",
      "Effect": "Allow",
      "Action": [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject"
      ],
      "Resource": "arn:aws:s3:::prod-orders-invoices-aps1/invoices/*"
    },
    {
      "Sid": "AllowListOnlyInvoicesPrefix",
      "Effect": "Allow",
      "Action": "s3:ListBucket",
      "Resource": "arn:aws:s3:::prod-orders-invoices-aps1",
      "Condition": {
        "StringLike": {
          "s3:prefix": ["invoices/*"]
        }
      }
    },
    {
      "Sid": "AllowConsumeOrdersQueue",
      "Effect": "Allow",
      "Action": [
        "sqs:ReceiveMessage",
        "sqs:DeleteMessage",
        "sqs:GetQueueAttributes"
      ],
      "Resource": "arn:aws:sqs:ap-south-1:123456789012:orders-events-queue"
    }
  ]
}
```

### Why `Resource` Distinction on S3 Matters (Common Mistake!)
- `s3:ListBucket` operates on the **bucket ARN** (`arn:aws:s3:::bucket-name`).
- `s3:GetObject` / `s3:PutObject` operate on **object ARNs** (`arn:aws:s3:::bucket-name/*`).
- Putting `"Resource": "arn:aws:s3:::bucket-name/*"` for `s3:ListBucket`—or `"Resource": "arn:aws:s3:::bucket-name"` for `s3:PutObject`—causes an immediate `403 AccessDenied`!

---

## 6. Debugging `AccessDenied` Errors in Production

1. **Read the Exact Exception Message:** AWS error messages usually reveal whether the block came from an **explicit deny** (`with an explicit deny in a service control policy / identity-based policy`) vs **implicit deny** (`no identity-based policy allows the s3:PutObject action`).
2. **Decode Encoded Authorization Failures (EC2/STS):**
   ```bash
   aws sts decode-authorization-message --encoded-message <ciphertext>
   ```
3. **Check Active Caller Identity:** Verify *which* role your container or CLI actually picked up!
   ```bash
   aws sts get-caller-identity
   ```
4. **Use the IAM Policy Simulator** (`https://policysim.aws.amazon.com`) or `aws iam simulate-principal-policy` before deploying policy changes.

---

## 7. Application Auth vs AWS IAM Auth (Keep Them Separate!)
- **End-User Auth (Spring Security + JWT / OAuth2 / Cognito):** Validates *which human customer* (`userId=42`, `ROLE_USER`) called `GET /api/v1/orders`.
- **AWS Infrastructure Auth (IAM Role):** Authorizes *your Spring Boot microservice* to talk to S3, SQS, Secrets Manager, or RDS.
- Never map end users 1:1 to AWS IAM Users! Use Spring Security RBAC for application authorization, and IAM Roles for service-to-service AWS API calls.

---

## 8. Cost, Security & Interview Perspective
- **Cost:** IAM Users, Groups, Roles, and Policies are **free**.
- **Security Best Practices:**
  - Never attach `AdministratorAccess` or `AmazonS3FullAccess` to application roles.
  - Enforce `Condition` keys (`aws:SourceVpc`, `aws:PrincipalOrgID`, `s3:prefix`, `kms:EncryptionContext`) for defense in depth.
  - Enable **IAM Access Analyzer** (free within single account) to automatically flag unintended public or cross-account S3/SQS/KMS access.
- **Interview Q:** *An IAM Role has `AdministratorAccess`, yet `s3:PutObject` still fails with `AccessDenied`. Name 4 possible causes.*
  - **A:** (1) An explicit `Deny` in the S3 Bucket Policy (e.g., enforcing HTTPS-only `aws:SecureTransport=false` or specific VPC Endpoint), (2) an AWS Organizations SCP blocking S3 outside approved regions, (3) an IAM Permissions Boundary attached to the role excluding S3, or (4) missing KMS key permission (`kms:GenerateDataKey`) on the bucket's SSE-KMS key!

---

## 9. Official References
- [IAM Policy Evaluation Logic](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_policies_evaluation-logic.html)
- [IAM Best Practices](https://docs.aws.amazon.com/IAM/latest/UserGuide/best-practices.html)

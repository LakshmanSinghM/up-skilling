# 03. AWS STS, Temporary Credentials & Roles for EC2 / ECS

## 1. The Problem
Static IAM access keys (`AKIA...` + secret key) never expire automatically. If a developer accidentally commits them to GitHub, bakes them into a Docker image (`ENV AWS_ACCESS_KEY_ID=...`), or stores them in GitHub Actions secrets, attackers steal them within seconds and spin up crypto-mining GPUs or exfiltrate S3 data.

## 2. Why AWS Provides STS
**AWS Security Token Service (STS)** issues short-lived, cryptographically scoped temporary credentials (`AccessKeyId` starting with `ASIA...`, `SecretAccessKey`, and `SessionToken`) with an automatic expiration window (typically 15 minutes to 12 hours). Even if leaked from memory, they auto-expire cleanly.

---

## 3. How `sts:AssumeRole` Works Internally

```mermaid
sequenceDiagram
    participant App as Spring Boot / CI Runner
    participant STS as AWS STS (Regional Endpoint)
    participant S3 as Amazon S3

    App->>STS: AssumeRole / Request Credentials (via IMDSv2 / ECS Metadata / OIDC)
    Note over STS: Validates Trust Policy (Who can assume?)
    STS-->>App: Temporary Credentials (ASIA..., Secret, SessionToken, Expiration)
    App->>S3: PutObject signed with SigV4 (includes SessionToken)
    Note over S3: Evaluates Role's Permissions Policy
    S3-->>App: 200 OK
```

Every IAM Role has **two distinct policy documents** (one of the most confused concepts in AWS):
1. **Trust Policy (`AssumeRolePolicyDocument`):** Answers **"WHO is allowed to assume this role?"** (e.g., `ecs-tasks.amazonaws.com`, `ec2.amazonaws.com`, `token.actions.githubusercontent.com`, or Account B).
2. **Permissions Policy:** Answers **"WHAT can the caller do once inside this role?"** (e.g., `s3:PutObject`, `sqs:SendMessage`).

---

## 4. How Workloads Get Temporary Credentials Automatically

### A. EC2 Instance Profiles & IMDSv2
- Attach an IAM Role to an EC2 instance via an **Instance Profile**.
- Your Spring Boot app (via AWS SDK `DefaultCredentialsProvider`) queries the link-local **Instance Metadata Service (IMDS)** at `http://169.254.169.254/latest/meta-data/iam/security-credentials/<role-name>`.
- **Why IMDSv2 is Mandatory:** Legacy **IMDSv1** (`GET` without a session token) enabled devastating **SSRF attacks** (e.g., Capital One breach)—if an application vulnerability tricked the server into fetching `http://169.254.169.254/...`, attackers stole the EC2 IAM Role!
- **IMDSv2** requires a `PUT` request with `X-aws-ec2-metadata-token-ttl-seconds` header first to obtain a session token, plus hop-limit = 1 (blocking Docker containers from leaking host EC2 credentials!). Always enforce **`HttpTokens = required`** (IMDSv2 only).

### B. ECS Fargate: Task Role vs Task Execution Role (Critical!)
When running Dockerized Spring Boot containers on Amazon ECS, **always separate these two roles**:

| Role | Who Uses It? | Typical Permissions Needed |
|---|---|---|
| **Task Execution Role (`executionRoleArn`)** | The **ECS Control Plane / Fargate Agent** *before/while starting your container* | `ecr:GetAuthorizationToken`, `ecr:BatchGetImage` (pull Docker image), `logs:CreateLogStream` / `logs:PutLogEvents` (ship stdout to CloudWatch), `secretsmanager:GetSecretValue` (only if ECS injects secrets into env vars at container boot) |
| **Task Role (`taskRoleArn`)** | **Your Spring Boot Java code** running *inside* the container | `s3:GetObject`, `sqs:SendMessage`, `secretsmanager:GetSecretValue` (if fetched dynamically via Java SDK), `kms:Decrypt` |

- **How Spring Boot reads the Task Role:** ECS injects `AWS_CONTAINER_CREDENTIALS_RELATIVE_URI` into the container's environment (`169.254.170.2/v2/credentials/...`). The AWS SDK for Java v2 automatically reads this endpoint and refreshes credentials before expiry—**zero code changes needed!**
- **Common Mistake:** Putting S3/SQS permissions on the `Task Execution Role` instead of the `Task Role` -> Spring Boot throws `Unable to load credentials from any of the providers in the chain` or `AccessDenied`!

### C. GitHub Actions OIDC (Zero Static Keys in CI/CD)
Instead of pasting `AWS_ACCESS_KEY_ID` into GitHub Repository Secrets, configure GitHub as an **IAM OIDC Identity Provider**. GitHub Actions mints a short-lived signed JWT per workflow run (`repo:org/order-service:ref:refs/heads/main`), exchanges it via `sts:AssumeRoleWithWebIdentity`, and pushes to ECR only from `main`.

---

## 5. Java SDK v2 Example: Cross-Account `AssumeRole`

Normally your Spring Boot app uses its own ECS Task Role automatically. You only call `StsClient` directly in code when assuming a role into **another AWS account** (e.g., a multi-tenant SaaS tool reading a customer's S3 bucket with an `ExternalId`):

```java
package com.example.aws.fundamentals;

import software.amazon.awssdk.auth.credentials.DefaultCredentialsProvider;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.sts.StsClient;
import software.amazon.awssdk.services.sts.auth.StsAssumeRoleCredentialsProvider;
import software.amazon.awssdk.services.sts.model.AssumeRoleRequest;

public class CrossAccountS3Access {

    public static S3Client buildCustomerS3Client(String customerRoleArn, String externalId) {
        StsClient stsClient = StsClient.builder()
                .region(Region.AP_SOUTH_1)
                .credentialsProvider(DefaultCredentialsProvider.create())
                .build();

        // Automatically caches AND refreshes temporary credentials before expiration!
        StsAssumeRoleCredentialsProvider assumeRoleProvider = StsAssumeRoleCredentialsProvider.builder()
                .stsClient(stsClient)
                .refreshRequest(() -> AssumeRoleRequest.builder()
                        .roleArn(customerRoleArn)
                        .roleSessionName("order-service-sync")
                        .externalId(externalId) // prevents Confused Deputy attacks!
                        .durationSeconds(900)   // 15 minutes
                        .build())
                .build();

        return S3Client.builder()
                .region(Region.AP_SOUTH_1)
                .credentialsProvider(assumeRoleProvider)
                .build();
    }
}
```

---

## 6. Failure Scenarios & Debugging

1. **Docker container on EC2 (`bridge` network) fails IMDSv2 credential fetch:**
   - **Cause:** IMDSv2 defaults `HttpPutResponseHopLimit = 1`, which blocks packets forwarded across a Docker bridge (`hop = 2`).
   - **Fix:** Prefer ECS Task Roles (`169.254.170.2`), or if running raw Docker on EC2, set `HttpPutResponseHopLimit = 2` (or better, migrate to ECS!).
2. **`STS ExpiredToken` in long-running Java apps:**
   - **Cause:** Developer manually called `stsClient.assumeRole(...)` once at `@PostConstruct` and cached the `Credentials` object forever in a field instead of using **`StsAssumeRoleCredentialsProvider`** or `DefaultCredentialsProvider`!
3. **`STS` Regional Endpoint Latency:**
   - Legacy global STS (`https://sts.amazonaws.com`) routes to `us-east-1`. Set `AWS_STS_REGIONAL_ENDPOINTS=regional` (or configure `.region(Region.AP_SOUTH_1)` on `StsClient`) to keep STS calls inside your local region (< 5 ms).

---

## 7. Security, Cost & Interview Perspective
- **Cost:** AWS STS API calls (`AssumeRole`, `GetCallerIdentity`) are **free**.
- **Interview Q:** *Why use `ExternalId` when assuming a third-party customer's IAM Role?*
  - **A:** Prevents the **Confused Deputy Problem**—an attacker who knows your SaaS vendor's AWS Account ID cannot trick your SaaS platform into assuming another customer's ARN unless they also know that victim customer's secret `ExternalId`.

---

## 8. Official References
- [AWS STS Temporary Security Credentials](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_credentials_temp.html)
- [Amazon ECS Task IAM Role](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/task-iam-roles.html)
- [Use IMDSv2](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-service.html)

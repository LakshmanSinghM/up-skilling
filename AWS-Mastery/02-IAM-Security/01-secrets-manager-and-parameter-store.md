# 01. AWS Secrets Manager & Systems Manager Parameter Store

## 1. The Problem
In local Docker Compose, you put `SPRING_DATASOURCE_PASSWORD=postgres` in `.env` or `application-prod.yml`. In production on AWS:
- Anyone with `ecs:DescribeTaskDefinition` or AWS Console read access can read plaintext environment variables (`value` in container definitions).
- Rotating a leaked database password requires updating dozens of task definitions and restarting every microservice simultaneously—causing downtime or dropped transactions.

## 2. Why AWS Provides Them
AWS offers **two** managed stores so you never bake secrets into JARs or Docker images:
1. **AWS Systems Manager (SSM) Parameter Store:** Hierarchical key-value config store (`/prod/order-service/db/url`, `/prod/order-service/stripe-key`) backed optionally by KMS (`SecureString`). Free for Standard parameters!
2. **AWS Secrets Manager:** Purpose-built secret vault with **automatic Lambda-driven credential rotation** (native RDS PostgreSQL/MySQL/Aurora integration), cross-region secret replication, and fine-grained resource policies.

---

## 3. Secrets Manager vs Parameter Store (Engineering Decision Matrix)

| Dimension | SSM Parameter Store (Standard) | SSM Parameter Store (Advanced) | AWS Secrets Manager |
|---|---|---|---|
| **Cost** | **Free** (up to 10,000 params) | `$0.05/param/mo` + API calls | **`$0.40/secret/month`** + `$0.05` per 10k API calls |
| **Max Size** | 4 KB | 8 KB | **64 KB** |
| **Encryption** | Optional KMS `SecureString` | Optional KMS `SecureString` | **Always encrypted with KMS** |
| **Automatic Rotation** | ❌ Manual / DIY EventBridge+Lambda | ❌ Manual / DIY | ✅ **Built-in native RDS/Redshift/DocumentDB rotation** |
| **Cross-Region Replication** | ❌ | ❌ | ✅ Built-in |
| **Best Use Case** | Non-secret config + static API keys/tokens (when rotation is manual) | Large config blobs (4–8 KB) | **RDS/Aurora DB credentials**, OAuth client secrets needing auto-rotation |

---

## 4. How It Works & Rotation Without Dropping Spring Boot Traffic

```mermaid
sequenceDiagram
    participant SM as AWS Secrets Manager
    participant RotLambda as Rotation Lambda
    participant RDS as RDS PostgreSQL
    participant ECS as Spring Boot App (HikariCP)

    Note over SM,RDS: Zero-Downtime Alternating-User Rotation
    SM->>RotLambda: Trigger 30-day rotation
    RotLambda->>RDS: Update password for alternating user (e.g. app_user_b)
    RotLambda->>SM: Mark new secret version AWSCURRENT (keep old AWSPREVIOUS!)
    ECS->>SM: Periodic cache refresh (e.g. every 15-60m) or on auth failure
    ECS->>RDS: New Hikari connections authenticate with AWSCURRENT
    Note over ECS,RDS: Existing pooled connections keep running until maxLifetime expires!
```

### Why Alternating Users Matter
If Secrets Manager overwrote the password of the *single* `postgres` user in place while your 10 Spring Boot pods still held the old password cached in memory, any HikariCP pool scale-up during the refresh window fails with `FATAL: password authentication failed`! Secrets Manager's **alternating-users** rotation strategy creates two DB users (`app_a`, `app_b`), flips only the inactive user's password, updates `AWSCURRENT`, and lets old connections drain gracefully.

---

## 5. When to Use / When NOT to Use
- **Use Parameter Store (`SecureString`):** Feature flags, service URLs, Redis hostnames, webhook secrets, or low-budget apps where 50 microservices each having 10 params would cost `$200/mo` in Secrets Manager vs **`$0` in Parameter Store**.
- **Use Secrets Manager:** RDS PostgreSQL/Aurora database passwords where compliance requires 30/90-day automated rotation, or cross-account/cross-region shared secrets.
- **When NOT to call either per HTTP request:** Never call `secretsManagerClient.getSecretValue()` inside a controller method! API throttling limits + network latency (`10–30 ms`) + API billing (`$0.05/10k calls`) will destroy throughput. **Always cache in memory** (with TTL or AWS Secrets Manager Caching Client).

---

## 6. Spring Boot 3 Integration

### Option A: Spring Cloud AWS 3.x (Declarative Config Import — Recommended)
Add `io.awspring.cloud:spring-cloud-aws-starter-secrets-manager` (or `spring-cloud-aws-starter-parameter-store`):

```yaml
# application-prod.yml — ZERO hardcoded passwords!
spring:
  config:
    import:
      - optional:aws-parameterstore:/config/order-service/prod/
      - aws-secretsmanager:prod/order-service/db
  datasource:
    url: jdbc:postgresql://${db_host}:5432/${db_name}
    username: ${username}       # Bound directly from Secrets Manager JSON keys!
    password: ${password}
    hikari:
      max-lifetime: 600000      # 10m — shorter than rotation window so pools cycle cleanly
```

### Option B: Direct AWS SDK v2 + Caching (Zero Extra Framework Magic)
Use `software.amazon.awssdk:secretsmanager` with AWS's official **`SecretCache`** (`com.amazonaws.secretsmanager:aws-secretsmanager-caching-java`) or a lightweight Caffeine cache:

```java
package com.example.aws.security;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;
import software.amazon.awssdk.services.secretsmanager.SecretsManagerClient;
import software.amazon.awssdk.services.secretsmanager.model.GetSecretValueRequest;

import java.time.Instant;
import java.util.concurrent.atomic.AtomicReference;

@Component
public class CachedStripeSecretProvider {

    private record CachedKey(String apiKey, Instant expiresAt) {}

    private final SecretsManagerClient secretsClient;
    private final ObjectMapper mapper;
    private final AtomicReference<CachedKey> cache = new AtomicReference<>();

    public CachedStripeSecretProvider(SecretsManagerClient secretsClient, ObjectMapper mapper) {
        this.secretsClient = secretsClient;
        this.mapper = mapper;
    }

    public String getStripeApiKey() {
        CachedKey current = cache.get();
        if (current != null && Instant.now().isBefore(current.expiresAt())) {
            return current.apiKey();
        }
        String json = secretsClient.getSecretValue(GetSecretValueRequest.builder()
                .secretId("prod/payment-service/stripe")
                .build()).secretString();
        try {
            JsonNode node = mapper.readTree(json);
            String key = node.get("apiKey").asText();
            cache.set(new CachedKey(key, Instant.now().plusSeconds(900))); // 15m TTL
            return key;
        } catch (Exception e) {
            throw new IllegalStateException("Failed to parse Stripe secret JSON", e);
        }
    }
}
```

### Option C: ECS Native Injection (`secrets` in Task Definition)
ECS can fetch secrets at container startup using the **Task Execution Role** and inject them as env vars—**simplest**, *but* rotating a secret won't take effect until tasks restart, and anyone inspecting the running container's environment (`docker inspect`) can view them. Prefer **Option A or B** (via **Task Role**) for rotatable secrets!

---

## 7. Production Architecture, Security & Failure Scenarios

- **Security:** Grant the ECS **Task Role** *only* `secretsmanager:GetSecretValue` (or `ssm:GetParametersByPath`) scoped to the exact secret ARN + `kms:Decrypt` on the CMK if using a custom KMS key.
- **Failure Scenario 1 — ECS Task Fails at Boot (`ResourceNotFoundException` or `AccessDeniedException`):**
  - Check whether your secret ARN has the random 6-character suffix (`arn:aws:secretsmanager:ap-south-1:123:secret:prod/db-AbC123`)—wildcard the 6-char suffix (`prod/db-??????`) in IAM policies, not exact name without suffix!
- **Failure Scenario 2 — Private Subnet Timeout Calling Secrets Manager:**
  - Containers in a private subnet without a NAT Gateway or **Interface VPC Endpoint (`com.amazonaws.<region>.secretsmanager`)** time out on startup!
- **Scaling:** Secrets Manager enforces high regional TPS quotas (~5,000+ RPS); in-memory caching keeps actual API calls near zero.
- **Cost:** Put 20 non-rotated config keys in **one JSON blob** in Secrets Manager (`$0.40/mo` total instead of 20 × `$0.40 = $8.00/mo`) or use free SSM Parameter Store Standard.

---

## 8. Interview Perspective
- **Q:** *Your Spring Boot service connects to RDS PostgreSQL via HikariCP and uses Secrets Manager with 30-day rotation. How do you ensure zero failed queries during rotation?*
  - **A:** Use Secrets Manager's alternating-user rotation strategy so `AWSPREVIOUS` stays valid while `AWSCURRENT` rolls out; configure HikariCP `maxLifetime` shorter than the rotation overlap window (e.g., 10–30 min); and fetch/refresh credentials dynamically using `SecretCache` (or better yet, place **RDS Proxy** or **IAM Database Authentication** in front of RDS so ECS tasks don't even manage static passwords!).

---

## 9. Official References
- [AWS Secrets Manager Rotation](https://docs.aws.amazon.com/secretsmanager/latest/userguide/rotating-secrets.html)
- [SSM Parameter Store](https://docs.aws.amazon.com/systems-manager/latest/userguide/systems-manager-parameter-store.html)

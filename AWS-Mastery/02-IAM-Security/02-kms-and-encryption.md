# 02. AWS KMS, Envelope Encryption & TLS in Transit

## 1. The Problem
Compliance (SOC 2, PCI-DSS, GDPR, RBI) requires encrypting database volumes, S3 customer uploads, SQS messages, and PII fields at rest—and encrypting every byte over the wire. Simply enabling encryption isn't enough: you must control *who* can decrypt what, audit every decryption, rotate keys safely, and avoid paying hundreds of dollars in KMS API call fees on millions of S3 objects.

## 2. Why AWS Provides KMS
**AWS Key Management Service (KMS)** is a managed Hardware Security Module (HSM) service where master cryptographic keys (**KMS Keys / CMKs**) **never leave FIPS 140-3 validated HSMs in plaintext**. Instead of building and backing up key vaults yourself, IAM and Resource Policies govern exact access to every cryptographic operation.

---

## 3. How It Works: Envelope Encryption

KMS limits direct `Encrypt()`/`Decrypt()` payloads to **4 KB**. To encrypt a 500 MB PDF or RDS disk, AWS services use **Envelope Encryption**:

```mermaid
flowchart LR
    App["Spring Boot / S3"] -->|"1. kms:GenerateDataKey"| KMS["AWS KMS HSM\n(Master Key never leaves!)"]
    KMS -->|"2. Returns Plaintext Data Key +\nEncrypted Data Key (CiphertextBlob)"| App
    App -->|"3. Encrypts 500MB file locally\nwith AES-256 Plaintext Data Key"| Cipher["Encrypted Payload +\nEncrypted Data Key stored together"]
    App -.->|"4. Wipes Plaintext Data Key from RAM"| App
```

To **decrypt** later: the app sends only the tiny **Encrypted Data Key** back to `kms:Decrypt`, receives the plaintext data key over TLS, decrypts the payload locally in memory, and wipes the key.

### AWS Owned vs AWS Managed vs Customer Managed Keys (CMK)

| Key Type | Cost | Rotation | Cross-Account Sharing & Custom Policy | Best For |
|---|---|---|---|---|
| **AWS Owned** | Free | Automatic | ❌ None | Default S3 SSE-S3 / basic DynamoDB encryption |
| **AWS Managed (`aws/s3`, `aws/rds`)** | Free | Every 1 year | ❌ Fixed policy (can't share cross-account!) | Single-account default encryption at zero key fee |
| **Customer Managed (CMK)** | **`$1.00/key/month`** + API calls | Configurable (every 90–365 days) | ✅ Full control (cross-account, custom grants, CloudTrail visibility) | **Production PII, cross-account snapshots/S3, regulated workloads** |

---

## 4. When to Use / When NOT to Use
- **Use Customer Managed Keys (CMKs):** Whenever data may be shared across AWS accounts (e.g., prod RDS snapshots restored into staging, cross-account S3 pipelines), when auditors require independent key revocation/rotation proof, or for field-level application encryption (`kms:Encrypt` on PII/tokens).
- **Use `aws/rds` / `SSE-S3`:** Non-regulated dev/staging environments to avoid `$1/key/mo` proliferation.
- **When NOT to call `kms.encrypt()` per high-QPS row:** Direct `kms:Encrypt` costs `$0.03 per 10,000 requests` and adds network latency + regional TPS limits (`1,200–10,000 RPS`). For high-throughput field encryption, use **AWS Encryption SDK (`DataKeyCaching`)** locally!

---

## 5. Spring Boot + Java SDK v2 Integration (Field-Level PII Encryption)

For ultra-sensitive fields stored in PostgreSQL/DynamoDB (e.g., SSN/Aadhaar/OAuth refresh tokens) using **Encryption Context** (authenticated metadata that binds ciphertext to a specific `tenantId` or `userId` to prevent ciphertext swapping!):

```java
package com.example.aws.security;

import org.springframework.stereotype.Service;
import software.amazon.awssdk.core.SdkBytes;
import software.amazon.awssdk.services.kms.KmsClient;
import software.amazon.awssdk.services.kms.model.DecryptRequest;
import software.amazon.awssdk.services.kms.model.EncryptRequest;

import java.nio.charset.StandardCharsets;
import java.util.Map;

@Service
public class TokenKmsCipherService {

    private final KmsClient kmsClient;
    private final String keyArn = "arn:aws:kms:ap-south-1:123456789012:alias/app-pii-key";

    public TokenKmsCipherService(KmsClient kmsClient) {
        this.kmsClient = kmsClient;
    }

    public byte[] encryptForTenant(String tenantId, String plaintext) {
        return kmsClient.encrypt(EncryptRequest.builder()
                .keyId(keyArn)
                .plaintext(SdkBytes.fromUtf8String(plaintext))
                // EncryptionContext is NOT secret, but MUST match identically on decrypt!
                .encryptionContext(Map.of("tenantId", tenantId))
                .build()).ciphertextBlob().asByteArray();
    }

    public String decryptForTenant(String tenantId, byte[] ciphertext) {
        return kmsClient.decrypt(DecryptRequest.builder()
                .keyId(keyArn)
                .ciphertextBlob(SdkBytes.fromByteArray(ciphertext))
                .encryptionContext(Map.of("tenantId", tenantId))
                .build()).plaintext().asString(StandardCharsets.UTF_8);
    }
}
```

---

## 6. Encryption in Transit (TLS)
- **Public Edge -> ALB / CloudFront:** Free **AWS Certificate Manager (ACM)** TLS 1.3 certificates (`ELBSecurityPolicy-TLS13-1-2-2021-06`).
- **ALB -> Spring Boot Container:** Usually HTTP inside the locked-down private VPC subnet (or mTLS/TLS if PCI-DSS strictly mandates end-to-end encryption inside VPC).
- **Spring Boot -> RDS PostgreSQL / ElastiCache Redis:** Always enforce TLS in transit (`?sslmode=verify-full` with AWS RDS CA bundle in HikariCP; `spring.data.redis.ssl.enabled=true` on ElastiCache).

---

## 7. Failure Scenarios, Cost Traps & Security

- **Cost Trap — S3 `SSE-KMS` Without S3 Bucket Keys:** Uploading/reading 100 million S3 objects with standard `SSE-KMS` triggers 100 million KMS API calls (`$300` in KMS fees alone!). **Always enable S3 Bucket Keys** (`bucket_key_enabled = true`)—S3 caches a temporary bucket-level key, slashing KMS API costs by **up to 99%**!
- **Security Trap — KMS Key Policy Lockout:** Unlike other AWS services, if a KMS Key Policy deletes the root account delegation (`"Principal": {"AWS": "arn:aws:iam::123456789012:root"}`), even `AdministratorAccess` IAM users **cannot** read or manage the key (you must open an AWS Support ticket to recover!). Always leave account root delegation enabled in the Key Policy and restrict via IAM.
- **Failure Scenario — Restoring an Encrypted RDS Snapshot:** You cannot convert an unencrypted RDS instance to KMS-encrypted in place—enable KMS encryption from Day 1 on every RDS, EBS, S3, and SQS resource!

---

## 8. Interview Perspective
- **Q:** *Why did your S3 upload succeed earlier, then fail with `403 AccessDenied` after enabling `SSE-KMS` on the bucket?*
  - **A:** Because `s3:PutObject` now requires **`kms:GenerateDataKey`** (and `kms:Decrypt` for multipart uploads / reads!) on the bucket's CMK in addition to S3 object permissions. Both the Role's IAM Policy and the KMS Key Policy must allow it.

---

## 9. Official References
- [AWS KMS Envelope Encryption](https://docs.aws.amazon.com/kms/latest/developerguide/concepts.html#enveloping)
- [Reducing KMS Costs with S3 Bucket Keys](https://docs.aws.amazon.com/AmazonS3/latest/userguide/bucket-key.html)

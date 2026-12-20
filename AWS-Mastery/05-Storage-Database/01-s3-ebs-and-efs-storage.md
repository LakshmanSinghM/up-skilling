# 01. Amazon S3, EBS & EFS Storage

## 1. The Problem
Storing user avatars, invoices, or video uploads on EC2 local disk fails as soon as Auto Scaling replaces the instance—and streaming 100 MB uploads *through* your Spring Boot Tomcat pods wastes JVM heap, threads, and double network bandwidth.

---

## 2. Choosing Between S3, EBS, and EFS

| Dimension | Amazon S3 (Object Storage) | Amazon EBS (Block Storage) | Amazon EFS (Managed NFS) |
|---|---|---|---|
| **Mental Model** | HTTP key-value blob store (`s3://bucket/key`) | Virtual NVMe SSD attached to **1 EC2 instance** | Shared network filesystem mounted across **many EC2 / ECS tasks** |
| **Scope** | Regional (replicated across ≥ 3 AZs, **11 9s durability**) | **Single AZ only!** (must snapshot to move AZs) | Multi-AZ regional filesystem |
| **Max File / Volume** | 5 TB per object, unlimited bucket | 64 TB per volume | Exabytes (scales automatically) |
| **Base Cost (`ap-south-1` / `us-east-1` approx)** | `~$0.023/GB/mo` (Standard) | `~$0.08/GB/mo` (`gp3`) | **`~$0.30/GB/mo`** (~13x more than S3!) |
| **When to Use** | User uploads, PDFs, backups, static web assets, Parquet logs | OS boot disk, self-hosted DB/Kafka data volumes | Legacy shared CMS files, shared ML model weights across Fargate tasks |
| **When NOT to Use** | POSIX random file-append writes / database files | Multi-AZ shared files across multiple containers | High-IOPS transactional databases (too high latency!) or simple blobs (use S3!) |

> **EBS Cost & Performance Tip:** Always choose **`gp3`** over legacy `gp2`—`gp3` is ~20% cheaper per GB and gives **3,000 baseline IOPS + 125 MB/s** regardless of disk size (whereas `gp2` throttles small 20 GB disks to 100 IOPS!).

---

## 3. Production S3 Pattern: Pre-Signed URLs (Bypass Spring Boot Completely!)

Never route `MultipartFile` uploads/downloads through Spring Boot APIs at scale. Let Spring Boot authenticate the user + mint a 5-minute **Pre-Signed URL**, and let React/Mobile upload **directly to S3**:

```mermaid
sequenceDiagram
    participant Client as React / Mobile Client
    participant API as Spring Boot ECS Task
    participant S3 as Amazon S3

    Client->>API: POST /api/v1/uploads/init (JWT + contentType=image/png)
    Note over API: Checks auth & file limits, saves PENDING row in RDS
    API->>API: Signs URL locally with Task Role STS key (0 network calls!)
    API-->>Client: 200 OK { uploadUrl, objectKey }
    Client->>S3: PUT <uploadUrl> (Binary bytes directly to S3!)
    S3-->>Client: 200 OK
    S3->>API: S3 Event -> SQS (async virus scan / thumbnail / mark READY in RDS)
```

### Java SDK v2 Pre-Signed URL Generation
```java
package com.example.aws.storage;

import org.springframework.stereotype.Service;
import software.amazon.awssdk.services.s3.model.PutObjectRequest;
import software.amazon.awssdk.services.s3.presigner.S3Presigner;
import software.amazon.awssdk.services.s3.presigner.model.PresignedPutObjectRequest;
import software.amazon.awssdk.services.s3.presigner.model.PutObjectPresignRequest;

import java.time.Duration;

@Service
public class MediaPresignService {

    private final S3Presigner presigner;

    public MediaPresignService(S3Presigner presigner) {
        this.presigner = presigner; // Create ONCE as @Bean(destroyMethod="close")!
    }

    public String createUploadUrl(String bucket, String key, String contentType) {
        PutObjectRequest objectRequest = PutObjectRequest.builder()
                .bucket(bucket)
                .key(key)
                .contentType(contentType) // Enforces exact Content-Type match!
                .build();

        PresignedPutObjectRequest presigned = presigner.presignPutObject(
                PutObjectPresignRequest.builder()
                        .signatureDuration(Duration.ofMinutes(5))
                        .putObjectRequest(objectRequest)
                        .build()
        );
        return presigned.url().toString();
    }
}
```

---

## 4. S3 Storage Classes, Security & Failure Scenarios
- **Lifecycle Policies (Cost Saver):** Transition logs/archives automatically: `Standard` -> `Standard-IA` (30d) -> `Glacier Instant Retrieval` (90d) -> `Glacier Deep Archive` (365d, `~$0.00099/GB/mo`!), or use **`S3 Intelligent-Tiering`** for unpredictable access patterns.
- **Security Hardening:** Enable **Block Public Access** at the *account* and *bucket* level; serve public media via **CloudFront Origin Access Control (OAC)**, never public S3 buckets!
- **Failure Scenario — Presigned URL Returns `403 SignatureDoesNotMatch`:**
  - Client sent a different `Content-Type` header than signed in `PutObjectRequest`, OR the ECS Task Role's STS token expired *earlier* than the 5-minute presigned URL duration (`S3Presigner` signs using the active STS credentials—keep duration ≤ remaining STS lifetime!).

---

## 5. Official References
- [Amazon S3 Presigned URLs](https://docs.aws.amazon.com/AmazonS3/latest/userguide/using-presigned-url.html)
- [Amazon EBS gp3 Volumes](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ebs-volume-types.html)

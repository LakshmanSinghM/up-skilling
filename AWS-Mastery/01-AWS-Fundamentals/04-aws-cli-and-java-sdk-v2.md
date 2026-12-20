# 04. AWS CLI v2 & AWS SDK for Java v2 in Spring Boot

## 1. The Problem
Developers often mix outdated AWS SDK v1 (`com.amazonaws:aws-java-sdk-*`, EOL / maintenance-only!) with modern **AWS SDK for Java v2 (`software.amazon.awssdk:*`)**, create a new `S3Client` per HTTP request (leaking thread pools and SSL handshakes), or put `if (isLocal)` credential switches into Java code instead of relying on AWS's standard credential chain.

---

## 2. AWS CLI v2 — Developer Essentials

Use AWS CLI v2 with **AWS IAM Identity Center (SSO)** profiles locally—never plaintext `~/.aws/credentials` for production accounts:

```bash
# Configure an SSO profile once
aws configure sso --profile prod-readonly

# Authenticate via browser MFA
aws sso login --profile prod-readonly

# Verify active identity & account ID before ANY destructive command!
aws sts get-caller-identity --profile prod-readonly

# Filter JSON server/client-side with JMESPath (--query)
aws ecs list-tasks --cluster prod-orders --query 'taskArns[]' --output table

# Read-only dry-run check before EC2/networking mutations
aws ec2 run-instances --dry-run ...
```

---

## 3. AWS SDK for Java v2 (`software.amazon.awssdk`)

### Why SDK v2 Instead of v1?
- **Non-blocking async I/O (`S3AsyncClient`, `SqsAsyncClient`)** built on Netty / CRT (`aws-crt-client`).
- **Modular artifacts + BOM (`bom`)**: Import only `s3`, `sqs`, `secretsmanager` instead of a 200 MB monolith JAR.
- **Pluggable HTTP clients:** Swap heavy Netty for lightweight `UrlConnectionHttpClient` (great for AWS Lambda cold starts!) or `ApacheHttpClient` (tuned connection pooling for Spring Boot Tomcat).

### The `DefaultCredentialsProvider` Chain (Zero Code Changes Across Environments!)
When you build a client with `DefaultCredentialsProvider.create()` (which is the **default** if omitted), the SDK checks in exact order:
1. Java System Properties (`aws.accessKeyId`, `aws.secretAccessKey`)
2. Environment Variables (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`)
3. Web Identity Token (`AWS_WEB_IDENTITY_TOKEN_FILE` — **EKS IRSA**)
4. Shared `~/.aws/credentials` / `~/.aws/config` SSO profile (**Local developer laptop**)
5. **ECS Container Credentials** (`AWS_CONTAINER_CREDENTIALS_RELATIVE_URI` — **ECS Fargate Task Role**)
6. **EC2 Instance Profile** via IMDSv2 (`169.254.169.254`)

**Result:** The **exact same Spring Boot JAR** uses your SSO/LocalStack credentials on your laptop, Task Role on ECS Fargate, and Instance Profile on EC2—with **zero `if/else` environment branching** in Java!

---

## 4. Production Spring Boot 3.x Integration

### `pom.xml` (Using AWS SDK v2 BOM)
```xml
<dependencyManagement>
    <dependencies>
        <dependency>
            <groupId>software.amazon.awssdk</groupId>
            <artifactId>bom</artifactId>
            <version>2.29.45</version>
            <type>pom</type>
            <scope>import</scope>
        </dependency>
    </dependencies>
</dependencyManagement>

<dependencies>
    <!-- Only pull the exact services you use -->
    <dependency>
        <groupId>software.amazon.awssdk</groupId>
        <artifactId>s3</artifactId>
    </dependency>
    <dependency>
        <groupId>software.amazon.awssdk</groupId>
        <artifactId>sts</artifactId>
    </dependency>
    <!-- Explicit lightweight or pooled HTTP client -->
    <dependency>
        <groupId>software.amazon.awssdk</groupId>
        <artifactId>apache-client</artifactId>
    </dependency>
</dependencies>
```

### Singleton Client Configuration with Explicit Timeouts & Retries
**Critical Rule:** AWS SDK clients (`S3Client`, `SqsClient`, `DynamoDbClient`) are **thread-safe** and hold internal HTTP connection pools. **Create them ONCE as Spring `@Bean` singletons**—never instantiate per request!

```java
package com.example.aws.config;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import software.amazon.awssdk.auth.credentials.DefaultCredentialsProvider;
import software.amazon.awssdk.core.client.config.ClientOverrideConfiguration;
import software.amazon.awssdk.core.retry.RetryMode;
import software.amazon.awssdk.http.apache.ApacheHttpClient;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.s3.S3Client;
import software.amazon.awssdk.services.s3.S3ClientBuilder;

import java.net.URI;
import java.time.Duration;

@Configuration
public class AwsClientsConfig {

    @Bean(destroyMethod = "close")
    public S3Client s3Client(
            @Value("${aws.region:ap-south-1}") String region,
            @Value("${aws.s3.endpoint-override:}") String endpointOverride) {

        ApacheHttpClient.Builder httpClient = ApacheHttpClient.builder()
                .maxConnections(100)
                .connectionTimeout(Duration.ofSeconds(2))
                .socketTimeout(Duration.ofSeconds(10));

        ClientOverrideConfiguration overrideConfig = ClientOverrideConfiguration.builder()
                .apiCallTimeout(Duration.ofSeconds(15))         // total budget incl. retries!
                .apiCallAttemptTimeout(Duration.ofSeconds(5))   // per-attempt HTTP timeout
                .retryStrategy(RetryMode.STANDARD)
                .build();

        S3ClientBuilder builder = S3Client.builder()
                .region(Region.of(region))
                .credentialsProvider(DefaultCredentialsProvider.create())
                .httpClientBuilder(httpClient)
                .overrideConfiguration(overrideConfig);

        // Enables seamless local testing against LocalStack (e.g. http://localhost:4566)
        if (endpointOverride != null && !endpointOverride.isBlank()) {
            builder.endpointOverride(URI.create(endpointOverride))
                   .forcePathStyle(true);
        }

        return builder.build();
    }
}
```

### Spring Cloud AWS vs Raw AWS SDK v2
- **Raw AWS SDK v2:** Zero magic, minimal dependency footprint, full control over HTTP client timeouts, ideal for **S3, STS, DynamoDB, KMS, Lambda**.
- **Spring Cloud AWS 3.x (`io.awspring.cloud:spring-cloud-aws-starter-*`):** Great productivity wrapper when you want `@SqsListener` declarative message consumers, Spring `PropertySource` integration for Secrets Manager/Parameter Store, and auto-configured Micrometer metrics.

---

## 5. Local Development Without Paying AWS Bills (LocalStack)
Run S3, SQS, SNS, and Secrets Manager locally in Docker Compose alongside PostgreSQL and Redis:
```yaml
services:
  localstack:
    image: localstack/localstack:3.8
    ports:
      - "4566:4566"
    environment:
      - SERVICES=s3,sqs,sns,secretsmanager
```
Then set `aws.s3.endpoint-override=http://localhost:4566` in `application-local.yml` (and leave it empty in production).

---

## 6. Common Mistakes & Failure Scenarios
1. **Unbounded SDK `apiCallTimeout`:** By default, `apiCallTimeout` is `null` (infinite across retries!). Always set both `apiCallAttemptTimeout` and `apiCallTimeout` so a flaky AWS endpoint cannot hang Tomcat threads indefinitely.
2. **Reading huge S3 `ResponseInputStream` without closing it:** Exhausts the `ApacheHttpClient` connection pool (`ConnectionPoolTimeoutException`)! Always wrap `s3Client.getObject(...)` in **`try (ResponseInputStream<GetObjectResponse> in = ...)`**.
3. **Leaving `AWS_ACCESS_KEY_ID` set on an EC2 instance:** Environment variables rank *higher* than EC2/ECS roles in `DefaultCredentialsProvider`! If old static keys sit in `/etc/environment`, your app silently ignores the IAM Role.

---

## 7. Official References
- [AWS SDK for Java 2.x Developer Guide](https://docs.aws.amazon.com/sdk-for-java/latest/developer-guide/home.html)
- [Spring Cloud AWS 3.x Documentation](https://docs.awspring.io/spring-cloud-aws/docs/3.2.0/reference/html/index.html)

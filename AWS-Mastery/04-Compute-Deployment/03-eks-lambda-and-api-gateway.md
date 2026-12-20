# 03. EKS Overview, AWS Lambda (Java) & API Gateway

## 1. EKS vs ECS Fargate: Honest Architectural Trade-Offs
- **Choose ECS Fargate** until you have a clear reason not to: zero control-plane fees (`$0` vs EKS's `$73/mo` per cluster), native IAM Task Roles, native ALB/CloudWatch integration, and 10x lower operational complexity.
- **Choose Amazon EKS (Managed Kubernetes)** when:
  - Your organization standardizes on Kubernetes across AWS + GCP/on-prem.
  - You already run Helm charts, ArgoCD GitOps, Karpenter node autoscaling, or Kubernetes Operators (Kafka Strimzi, Flink, Prometheus Operator).
  - You manage dozens of services with a dedicated Platform/SRE team.
  - *Note on IAM in EKS:* Pods assume IAM Roles via **IRSA** (IAM Roles for Service Accounts) or **EKS Pod Identity** (`DefaultCredentialsProvider` handles it transparently!).

---

## 2. AWS Lambda for Java Developers

### The Problem with Traditional Java on Lambda
A standard Spring Boot REST app packaged in a fat JAR takes **3–8 seconds** for a cold start on AWS Lambda due to classpath scanning, reflection, and Hibernate initialization.

### How Modern Java Solves Lambda Cold Starts
1. **AWS Lambda SnapStart (Java 17 & Java 21 — Free!):** Snapshots the initialized Firecracker microVM memory/disk state *after* JVM startup + Spring initialization, restoring new invocations in **< 200–500 ms** instead of 6 seconds! *(Caveat: refresh random seeds, network sockets, and dynamic timestamps using CRaC `beforeCheckpoint`/`afterRestore` hooks.)*
2. **Keep Dependencies Lean:** For simple SQS/S3/EventBridge Lambdas, skip Hibernate/Tomcat completely—use plain Java 21 + AWS SDK v2 with **`UrlConnectionHttpClient`** (lighter & faster startup than Netty/Apache!) or **AWS Lambda Powertools for Java** / **Quarkus / Micronaut**.
3. **Never connect 1,000 concurrent Lambdas directly to RDS PostgreSQL:** Each Lambda invocation creates its own Hikari pool, exhausting `max_connections` instantaneously! Put **RDS Proxy** in front of RDS or use **DynamoDB** (HTTPS API, zero connection pool).

```java
package com.example.aws.lambda;

import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;
import com.amazonaws.services.lambda.runtime.events.SQSEvent;
import software.amazon.awssdk.http.urlconnection.UrlConnectionHttpClient;
import software.amazon.awssdk.services.s3.S3Client;

// Initialize SDK clients in static/constructor scope ONCE during INIT phase (reused across warm invokes!)
public class OrderEventLambda implements RequestHandler<SQSEvent, String> {

    private static final S3Client S3 = S3Client.builder()
            .httpClientBuilder(UrlConnectionHttpClient.builder())
            .build();

    @Override
    public String handleRequest(SQSEvent event, Context context) {
        for (SQSEvent.SQSMessage msg : event.getRecords()) {
            context.getLogger().log("Processing SQS messageId=" + msg.getMessageId());
        }
        return "PROCESSED:" + event.getRecords().size();
    }
}
```

---

## 3. Amazon API Gateway

| Type | Protocol & Cost | Key Features | When to Use |
|---|---|---|---|
| **HTTP API (v2)** | HTTP/WebSocket, **`~$1.00 / 1M requests`** (~70% cheaper) | Native JWT/Cognito authorizers, CORS, fast proxy to Lambda or **Private ALB (via VPC Link)** | Modern stateless APIs needing cheap rate-limiting/JWT edge |
| **REST API (v1)** | HTTP, **`~$3.50 / 1M requests`** | Usage Plans & API Keys per partner, request/response Velocity transforms, AWS WAF direct attach, caching | Public developer portals selling tiered API keys (`100 req/s` for Gold tier) |

- **API Gateway vs ALB:** Use **ALB** in front of ECS Fargate for internal/standard microservices (`~$16/mo` + LCU—much cheaper than API Gateway at high sustained RPS like 5,000 req/s!). Put **API Gateway** in front when exposing **Lambda APIs**, **partner API Key Usage Plans**, or **WebSocket connection management** for serverless backends.

---

## 4. Module 4 Hands-On Assignment & Knowledge Check
1. **Assignment:** Build the multi-stage Spring Boot 3 `Dockerfile` from File 02 locally (`docker build`), inspect final image size (`docker images`), and test graceful `SIGTERM` handling with `docker stop -t 30 <container>` verifying Spring logs `Commencing graceful shutdown` rather than immediate kill.
2. **Knowledge Check:**
   - *Why shouldn't ECS Target Tracking scale Spring Boot services based on Average Memory Utilization?* -> G1GC holds heap up toward `-Xmx` intentionally; scale on `ALBRequestCountPerTarget` or CPU instead.
   - *What happens if you use shell-form `ENTRYPOINT java -jar app.jar` in ECS?* -> `/bin/sh` becomes PID 1 and swallows `SIGTERM`, causing every ECS rolling deploy to wait `stopTimeout` and hard-kill active requests with `SIGKILL`.
   - *How do you keep a burst of 500 concurrent Java Lambdas from crashing RDS PostgreSQL?* -> Route through **Amazon RDS Proxy** and minimize per-Lambda connection count (`1`).

---

## 5. Official References
- [AWS Lambda SnapStart for Java](https://docs.aws.amazon.com/lambda/latest/dg/snapstart.html)
- [Choosing Between HTTP APIs and REST APIs](https://docs.aws.amazon.com/apigateway/latest/developerguide/http-api-vs-rest.html)

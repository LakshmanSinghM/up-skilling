# 01. CloudWatch, X-Ray, OpenTelemetry, CloudTrail & Prometheus/Grafana

## 1. The Problem
When your ECS service drops requests at 2 AM, you need to correlate **ALB 5xx latency spikes**, **Spring Boot JSON error logs**, **RDS CPU/IOPS**, **JVM GC pauses**, and **distributed trace spans** across 3 microservices—and verify via **CloudTrail** whether someone changed a Security Group 10 minutes earlier.

---

## 2. AWS Native Observability vs Your Existing Stack (Prometheus / Grafana / Loki)

| Signal | Your Self-Managed Stack | AWS Native Equivalent | AWS Managed Open-Source Option |
|---|---|---|---|
| **Metrics** | Prometheus + Micrometer | **CloudWatch Metrics** (`AWS/ApplicationELB`, `AWS/RDS`, `AWS/ECS`, custom EMF) | **Amazon Managed Service for Prometheus (AMP)** |
| **Dashboards** | Grafana | **CloudWatch Dashboards** | **Amazon Managed Grafana (AMG)** |
| **Logs** | Grafana Loki | **CloudWatch Logs + Logs Insights** | OpenSearch Service / Fluent Bit -> S3/Loki |
| **Tracing** | OpenTelemetry + Tempo/Jaeger | **AWS X-Ray** | **ADOT (AWS Distro for OpenTelemetry)** -> X-Ray / Tempo |
| **Audit / Drift** | N/A | **AWS CloudTrail** (who called what AWS API) + **AWS Config** (resource change history) | Same |

### Engineering Decision: Which Should You Use?
- **Use CloudWatch** *at minimum* for AWS infrastructure metrics (ALB `HTTPCode_Target_5XX_Count`, `TargetResponseTime` p99, RDS `DatabaseConnections`, `FreeStorageSpace`, `SQS ApproximateAgeOfOldestMessage`) because AWS emits these out of the box with zero agents.
- **Keep OpenTelemetry + Micrometer** inside Spring Boot 3 (vendor-neutral!) rather than hardcoding AWS X-Ray SDK (`com.amazonaws:aws-xray-recorder-sdk-*`)—you can ship OTel traces to **AWS X-Ray** today via the **ADOT sidecar** or switch to Grafana Tempo tomorrow with zero Java code edits!
- **Keep Grafana + AMP/Prometheus + Loki** if your team runs 10+ microservices and needs rich PromQL histogram percentiles (`histogram_quantile(0.99, ...)`), high-cardinality trace-to-log linking, and lower cost than CloudWatch Logs (`$0.50/GB` ingestion!).

---

## 3. CloudWatch Logs, Metrics & Embedded Metric Format (EMF)
- **CloudWatch Logs Cost Trap:** Always ship **compact single-line JSON logs** (`LogstashEncoder` or Spring Boot 3.4 structured JSON) and set **Retention = 14 or 30 days** (`retention_in_days = 30` in Terraform—default is `Never Expire`!).
- **CloudWatch Logs Insights:** Fast SQL-like query engine over JSON logs across all ECS tasks:
```sql
fields @timestamp, traceId, orderId, @message
| filter level = "ERROR" and status >= 500
| sort @timestamp desc
| limit 50
```
- **CloudWatch EMF (Embedded Metric Format):** Instead of calling expensive `cloudwatch:PutMetricData` APIs (`$0.01/1k` calls), emit JSON metrics to stdout; CloudWatch parses them into custom metrics automatically at zero extra SDK network latency!

---

## 4. Spring Boot 3 + OpenTelemetry -> AWS X-Ray (Zero Vendor Lock-In)
Add `io.micrometer:micrometer-tracing-bridge-otel` + `io.opentelemetry:opentelemetry-exporter-otlp`:
```yaml
# application-prod.yml
management:
  tracing:
    sampling:
      probability: 0.10     # Sample 10% of normal traces (100% in staging!) to control X-Ray/OTel bills
  otlp:
    tracing:
      endpoint: http://localhost:4318/v1/traces  # ADOT Collector sidecar in same ECS Task!
```
In ECS, attach the tiny **`amazon/aws-otel-collector`** sidecar container inside the same Task Definition (`awsvpc` localhost `4318`)—it enriches spans with ECS metadata and exports to **AWS X-Ray** (or AMP/Tempo).

---

## 5. CloudTrail & AWS Config (Security & Change Forensics)
- **CloudTrail:** Records *every* AWS control-plane API call (`rds:ModifyDBInstance`, `ec2:AuthorizeSecurityGroupIngress`, `ecs:UpdateService`) with IAM user/role, source IP, and timestamp. First 90 days of Management Events are **free** in Event History; archive long-term to an immutable S3 bucket.
- **AWS Config:** Records configuration snapshots over time and alerts on compliance violations (e.g., `"S3 bucket became public"`, `"RDS encryption disabled"`). *Cost warning:* Only enable Config on resources you actually audit—high-churn ephemeral ENIs/lambdas generate `$0.003/config-item` recording charges.

---

## 6. Official References
- [AWS Distro for OpenTelemetry (ADOT) on ECS](https://aws-otel.github.io/docs/setup/ecs)
- [CloudWatch Logs Insights Query Syntax](https://docs.aws.amazon.com/AmazonCloudWatch/latest/logs/CWL_QuerySyntax.html)

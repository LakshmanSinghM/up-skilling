# Module 07: Monitoring, Observability & Production Debugging

## Engineering Objective
Instrument Spring Boot microservices across **CloudWatch**, **OpenTelemetry / X-Ray**, and **CloudTrail**—knowing how AWS native observability compares to **Prometheus + Grafana + Loki** and systematically triaging live production outages.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-cloudwatch-xray-cloudtrail-and-otel.md](./01-cloudwatch-xray-cloudtrail-and-otel.md) | CloudWatch Metrics/Logs/Alarms/EMF, X-Ray & **OpenTelemetry (OTel)** with Spring Boot 3, CloudTrail & AWS Config, **AWS vs Prometheus/Grafana/Loki** |
| [02-production-incident-troubleshooting-runbooks.md](./02-production-incident-troubleshooting-runbooks.md) | 7 Live Triage Playbooks: High CPU, JVM OOM (`Exit Code 137`), Slow APIs, HikariCP exhaustion, 5xx errors, ECS crash loops, Traffic spikes, Assignment & Knowledge Check |

---

## Prerequisites
- [Module 04 — Compute & Deployment](../04-Compute-Deployment/README.md) & [Module 05 — Database & Storage](../05-Storage-Database/README.md).

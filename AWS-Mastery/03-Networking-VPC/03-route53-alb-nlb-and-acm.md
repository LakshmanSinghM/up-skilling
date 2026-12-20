# 03. Route 53, ALB vs NLB & ACM TLS Termination

## 1. The Problem
Running Nginx manually on an EC2 instance creates a single point of failure, requires cron-based Certbot/Let's Encrypt renewals, and forces manual Nginx upstream edits whenever Spring Boot containers scale up or crash.

---

## 2. Amazon Route 53 (DNS)
- **Alias Records vs `CNAME`:** Standard DNS forbids `CNAME` at the zone apex (`example.com`, only `api.example.com`). Route 53 **Alias** records work at the zone apex (`example.com -> ALB`), update automatically when ALB IPs scale/change, and **Route 53 queries to AWS Alias targets are free!**
- **Routing Policies:**
  - **Simple / Weighted:** Canary releases across two ALBs (`95% v1`, `5% v2`).
  - **Latency-Based:** Routes Indian users to `ap-south-1` ALB and European users to `eu-central-1` ALB.
  - **Failover (Active-Passive):** Health-check primary region; automatically flips DNS to DR region on failure (keep TTL `30s`–`60s`).

---

## 3. ALB vs NLB (Engineering Comparison)

| Feature | Application Load Balancer (ALB) | Network Load Balancer (NLB) |
|---|---|---|
| **OSI Layer** | **Layer 7** (HTTP/1.1, HTTP/2, gRPC, WebSockets) | **Layer 4** (TCP, UDP, TLS) |
| **Static IPs** | Dynamic (use Route 53 Alias; attach Global Accelerator if static IPs needed) | **Static IP per AZ** (or Elastic IP) |
| **Routing Intelligence** | Path (`/api/orders/*`), Host (`admin.app.com`), HTTP Headers, JWT claims | Port / IP only |
| **WAF & Cognito** | ✅ Direct AWS WAF + OIDC integration | ❌ Not directly supported |
| **Latency & Throughput** | Sub-millisecond overhead; millions of RPS | **Microseconds**, tens of millions of RPS, preserves client source IP natively |
| **When to Use** | **Default for all Spring Boot REST, GraphQL, gRPC & WebSocket APIs** | Ultra-low-latency TCP/MQTT, fixed-IP partner whitelisting, PrivateLink provider |

---

## 4. AWS Certificate Manager (ACM) & TLS Termination
- **Public SSL/TLS certificates in ACM are 100% FREE** and **auto-renew** (when validated via Route 53 DNS `CNAME` records).
- Attach the ACM cert to your **ALB HTTPS (`443`) listener** (`ELBSecurityPolicy-TLS13-1-2-2021-06`), and configure an automatic `80 -> 443` `301` redirect rule.
- Your Spring Boot service receives clean HTTP on `8080` inside the locked-down private subnet—reading real client IPs via `X-Forwarded-For` (`server.forward-headers-strategy: framework` in `application.yml`!).

---

## 5. Spring Boot Health Checks & Zero-Downtime Deregistration

```yaml
# application-prod.yml — Required behind ALB!
server:
  port: 8080
  shutdown: graceful
  forward-headers-strategy: framework   # honors ALB X-Forwarded-For / X-Forwarded-Proto!

spring:
  lifecycle:
    timeout-per-shutdown-phase: 25s

management:
  endpoint:
    health:
      probes:
        enabled: true
      group:
        readiness:
          include: readinessState,db,redis
```

- Point the ALB Target Group health check at **`GET /actuator/health/readiness`** (Interval `15s`, Timeout `5s`, Healthy threshold `2`, Unhealthy threshold `3`).
- **Deregistration Delay (Draining):** Default ALB `deregistration_delay` is `300s` (5 minutes), slowing down every rolling deploy! Lower it to **`30s`** (matching Spring's `25s` graceful shutdown) so old containers drain active HTTP calls quickly without dropping 502s.

---

## 6. Failure Scenarios (Decoding ALB 502 vs 504)
- **`502 Bad Gateway`:** ALB connected to Spring Boot, and Spring Boot crashed, reset the TCP socket, or returned malformed HTTP—often caused by Tomcat `keep-alive` closing *earlier* than ALB's default **60-second idle timeout**! **Fix:** Set Tomcat `server.tomcat.keep-alive-timeout: 65s` (> ALB's 60s idle timeout) so ALB always closes idle connections cleanly first.
- **`504 Gateway Timeout`:** Spring Boot accepted the request but failed to respond within ALB's `idle_timeout` (`60s`)—caused by slow SQL queries, deadlocks, or missing downstream HTTP timeouts.

---

## 7. Module 3 Hands-On Assignment & Knowledge Check
1. **Assignment:** Sketch (or write in Terraform) a 3-tier VPC (`10.30.0.0/16`) with 2 AZs: Public subnets (`alb-sg`), Private App subnets (`app-sg` allowing `:8080` ONLY from `alb-sg`), Isolated DB subnets (`rds-sg` allowing `:5432` ONLY from `app-sg`), plus a free S3 Gateway Endpoint.
2. **Knowledge Check:**
   - *Why set Tomcat `keep-alive-timeout` > ALB `idle_timeout` (60s)?* -> Eliminates race-condition `502 Bad Gateway` errors when ALB reuses a socket just as Tomcat closes it.
   - *Why do you lose 5 IPs per AWS subnet?* -> Reserved by AWS VPC router, DNS, and broadcast addresses.
   - *Which load balancer gives static IPs per AZ without Global Accelerator?* -> **NLB**.

---

## 8. Official References
- [Application Load Balancers](https://docs.aws.amazon.com/elasticloadbalancing/latest/application/introduction.html)
- [AWS Certificate Manager](https://docs.aws.amazon.com/acm/latest/userguide/acm-overview.html)

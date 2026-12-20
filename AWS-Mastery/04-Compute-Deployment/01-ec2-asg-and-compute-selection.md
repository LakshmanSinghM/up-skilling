# 01. EC2, Auto Scaling Groups & Compute Selection (EC2 vs Fargate vs EKS vs Lambda)

## 1. The Problem
"Where should we run our Spring Boot microservices?" Picking EKS for 4 services wastes months on Kubernetes control-plane upgrades; putting spiky batch webhooks on 24/7 EC2 wastes money; putting heavy 200-ms Spring Boot REST APIs naively on Lambda creates cold-start p99 spikes.

---

## 2. EC2 Foundations (For When You Manage VMs)
- **AMI (Amazon Machine Image):** Golden OS template (prefer **Amazon Linux 2023** or Ubuntu LTS baked via Packer with Docker/CloudWatch agent pre-installed—immutable infrastructure!).
- **Instance Family Naming (`m7g.large`):**
  - `m` = General purpose (`c` = compute-optimized, `r` = RAM-optimized, `t` = burstable CPU credits)
  - `7` = Generation (newer = faster + cheaper!)
  - `g` = **AWS Graviton (ARM64)** -> **~20–30% better price/performance for Java 17/21!** (Just compile Docker multi-arch `linux/arm64`).
  - **Burstable Warning (`t3`/`t4g`):** Never run sustained high-CPU production Java workloads on `t3`—when CPU credits hit zero, performance throttles sharply unless `unlimited` mode triggers extra charges! Use `m6i`/`m7g` or `c7g` for steady prod.
- **Launch Templates + Auto Scaling Groups (ASG):** Never deploy standalone pets (`aws ec2 run-instances`). Wrap EC2 in a **Launch Template** (AMI, instance type, IMDSv2 enforced, SG, IAM Instance Profile) inside a Multi-AZ **ASG** behind an ALB—if an AZ or EC2 dies, ASG replaces it automatically.

---

## 3. The Compute Decision Matrix

| Criteria | EC2 + ASG | **ECS Fargate (Recommended Default)** | Amazon EKS (Kubernetes) | AWS Lambda |
|---|---|---|---|---|
| **Ops Burden** | High (OS patching, SSH/SSM, AMI baking) | **Very Low** (serverless containers, no nodes!) | High (K8s upgrades, CNI, Ingress, Helm, node pools) | **Lowest** (function code only) |
| **Java Fit** | Any JVM workload | **Ideal for Spring Boot 3 microservices** | Ideal when org already runs K8s at scale | Short event/cron/webhook jobs (< 15 min), or SnapStart APIs |
| **Startup / Scaling Speed** | Slow (minutes for new EC2 boot) | Moderate (30–60s task pull + JVM boot) | Fast if warm nodes exist; 1–3m if Karpenter scales nodes | **Milliseconds–seconds** (SnapStart) |
| **Cost Profile** | Cheapest per vCPU at high steady utilization (Reserved/Spot) | ~15–20% premium over raw EC2, huge ops savings (`Fargate Spot` cuts 70%!) | `$0.10/hr` (`$73/mo`) per cluster + EC2/Fargate nodes | Pay per ms (`$0` at idle!) — expensive at sustained high QPS |
| **When NOT to Use** | Simple stateless containers | GPU/custom Linux kernel modules or huge daemonsets | Small teams (< 15 services) without dedicated platform engineers | Long-running sockets, WebSockets, heavy stateful caches, > 15m jobs |

---

## 4. Production Rule of Thumb for Java Teams
- **Default to ECS Fargate** for 90% of Spring Boot REST/Kafka/SQS microservices.
- **Choose EKS** when you need multi-cloud portability, complex Kubernetes operators (Spark/Flink/Strimzi), Istio service mesh, or already have a dedicated Kubernetes platform team managing 30+ services.
- **Choose Lambda** for asynchronous S3/SQS/EventBridge glue handlers, scheduled cron triggers, and bursty low-traffic endpoints.

---

## 5. Official References
- [Amazon EC2 Instance Types](https://aws.amazon.com/ec2/instance-types/)
- [AWS Graviton for Java Workloads](https://github.com/aws/aws-graviton-getting-started/blob/main/java.md)

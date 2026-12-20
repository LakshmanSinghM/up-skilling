# 01. Amazon SQS, SNS & EventBridge

## 1. The Problem
When `OrderService` synchronously calls `EmailService`, `InvoicePdfService`, and `LoyaltyService` over HTTP during checkout, a slowdown in `EmailService` makes checkouts time out—and if `LoyaltyService` is down for 10 seconds, points are permanently lost.

## 2. Why AWS Provides Managed Messaging
Instead of operating RabbitMQ or Kafka clusters for simple async decoupling, **SQS**, **SNS**, and **EventBridge** are 100% serverless (zero brokers to patch, `$0` when idle, Multi-AZ durable by default).

---

## 3. Amazon SQS (Point-to-Point Durable Queue)

### Standard vs FIFO Queues

| Feature | SQS Standard | SQS FIFO (`.fifo`) |
|---|---|---|
| **Throughput** | **Nearly unlimited** TPS | 300 msg/s (3,000 msg/s with batching; higher with High-Throughput FIFO) |
| **Ordering** | Best-effort (messages may arrive out of order!) | **Strict FIFO ordering per `MessageGroupId`** |
| **Delivery** | **At-least-once** (occasional duplicates possible) | **Exactly-once processing** (5-minute deduplication window via `MessageDeduplicationId`) |
| **Cost** | `$0.40 / 1M requests` | `$0.50 / 1M requests` |
| **When to Use** | 95% of async jobs (emails, PDFs, thumbnails) where consumers are idempotent | Ordered ledger state transitions (`OrderCreated -> OrderPaid -> OrderCancelled` per `orderId`) |

### Critical SQS Internals You Must Configure
1. **Visibility Timeout (Default `30s`):** When Consumer A receives a message, SQS *hides* it rather than deleting it. If Consumer A crashes before calling `DeleteMessage`, SQS makes it visible again after `VisibilityTimeout`.
   - **Trap:** If PDF generation takes `45s` while `VisibilityTimeout = 30s`, Consumer B picks up the *same message* at `t=30s` and processes it twice! **Rule:** Set `VisibilityTimeout >= 6 × max_processing_time` (or heartbeat-extend it).
2. **Long Polling (`WaitTimeSeconds = 20`):** Always set `WaitTimeSeconds = 20` (not `0` short polling, which charges empty `ReceiveMessage` bills continuously!).
3. **Dead-Letter Queue (`RedrivePolicy`):** Always attach a DLQ with `maxReceiveCount = 3` (or `5`). Without a DLQ, one malformed "poison pill" JSON payload crashes your Spring consumer in an infinite loop forever!

---

## 4. Amazon SNS + SQS Fan-Out Pattern

**SNS** is a push-based Pub/Sub topic (`1 publisher -> N subscribers`), while **SQS** buffers messages durably per consumer:

```mermaid
flowchart LR
    OrderSvc["Order Service"] -->|"Publish OrderCreated\n(Once)"| SNS["SNS Topic: order-events\n(Filter Policy: eventType=CREATED)"]
    SNS -->|"Push"| Q1["SQS: email-queue"] --> Email["Email Service"]
    SNS -->|"Push"| Q2["SQS: analytics-queue"] --> Analytics["Analytics Worker"]
    SNS -->|"Push"| Q3["SQS: billing-queue"] --> Billing["Billing Service"]
    Q3 -.->|"After 3 fails"| DLQ["billing-dlq"]
```

- **Why SNS -> SQS instead of SNS -> HTTP directly?** If `BillingService` deploys or crashes for 30 seconds, direct SNS HTTP push drops messages after brief retries; wrapping each subscriber in its own **SQS queue** gives independent buffering, backpressure, retries, and DLQs!

---

## 5. Amazon EventBridge
- **What it is:** Serverless **event router** matching JSON payloads using declarative rules across AWS services (`S3`, `ECS Task State Change`, `RDS Failover`), SaaS partners (Stripe/Auth0/Zendesk), and custom Spring domain events.
- **When to Use over SNS:** When you need **content-based JSON filtering** (`detail.amount > 10000 AND detail.country == "IN"`), **EventBridge Pipes/Scheduler** (cron jobs replacing `@Scheduled` across clustered ECS tasks!), or routing AWS infrastructure events (e.g., ECS stopped-task alerts to Slack).

---

## 6. Official References
- [Amazon SQS Visibility Timeout & DLQs](https://docs.aws.amazon.com/AWSSimpleQueueService/latest/SQSDeveloperGuide/sqs-visibility-timeout.html)
- [Fanout with SNS and SQS](https://docs.aws.amazon.com/sns/latest/dg/sns-common-scenarios.html)

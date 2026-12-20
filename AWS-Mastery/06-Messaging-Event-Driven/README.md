# Module 06: Messaging & Event-Driven Architecture

## Engineering Objective
Decouple Spring Boot microservices asynchronously using **SQS**, **SNS**, **EventBridge**, **Amazon MSK (Kafka)**, and **Kinesis**—handling visibility timeouts, dead-letter queues, ordering guarantees, and idempotent consumers reliably.

---

## Module Contents

| File | Core Topics |
|---|---|
| [01-sqs-sns-and-eventbridge.md](./01-sqs-sns-and-eventbridge.md) | SQS Standard vs FIFO, Visibility Timeout, Long Polling, DLQs, SNS Fan-Out, EventBridge rules |
| [02-msk-kafka-and-kinesis-comparison.md](./02-msk-kafka-and-kinesis-comparison.md) | **SQS vs SNS vs EventBridge vs MSK (Kafka) vs Kinesis** architectural decision matrix & cost reality |
| [03-spring-boot-idempotent-consumers.md](./03-spring-boot-idempotent-consumers.md) | Spring Cloud AWS 3 `@SqsListener`, AWS SDK v2 `SqsClient`, DB idempotency, Lambda SQS triggers, Assignment & Knowledge Check |

---

## Prerequisites
- [Module 01](../01-AWS-Fundamentals/README.md) & [Module 05](../05-Storage-Database/README.md).

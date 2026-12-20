# 02. SQS vs SNS vs EventBridge vs Amazon MSK (Kafka) vs Kinesis

## 1. The Problem
Backend engineers who already know Apache Kafka often default to provisioning **Amazon MSK (Managed Kafka)** for everything—paying `$300–$800+/month` for 3 Multi-AZ Kafka brokers, ZooKeeper/KRaft management, partition rebalancing, and cross-AZ data transfer—when a `$2/month` **SNS + SQS** setup would have been simpler and more resilient.

---

## 2. Head-to-Head Architectural Matrix

| Dimension | SQS (+ SNS) | EventBridge | Amazon MSK (Managed Kafka) | Amazon Kinesis Data Streams |
|---|---|---|---|---|
| **Pattern** | Queue / Fan-out PubSub | Content-routed Event Bus | **Distributed Append-Only Commit Log** | Serverless Streaming Log |
| **Message Replay?** | ❌ Deleted once ACKed (`DeleteMessage`) | ❌ (unless Archiving enabled — slow) | ✅ **Yes (days/months/infinite compaction!)** | ✅ Yes (24h–365d retention) |
| **Throughput & Latency** | Practically unlimited (`100k+ msg/s`), `~15–50 ms` | ~10k+ events/s, `~100–500 ms` | **Millions msg/s**, single-digit `ms` | `1 MB/s write / 2 MB/s read` per Shard (or On-Demand) |
| **Consumer Scaling** | Scale ECS tasks freely up to 1,000+ workers | Routes to up to 5 targets/rule | Max concurrent consumers = **Partition count**! | Max consumers = Shard count (or Enhanced Fan-Out) |
| **Idle Cost** | **`$0/month`** | **`$0/month`** | **`~$250–$600+/mo`** (Provisioned brokers; MSK Serverless still has base/hourly costs) | `~$11/mo` per shard (On-Demand `~$0.04/hr` stream fee) |

---

## 3. Clear Engineering Decision Rules

1. **Choose SNS + SQS (Default 80% Choice):**
   - Decoupling microservices (`OrderCreated -> Billing + Email`), background job workers, DLQs, or smooth load-leveling. Zero cluster sizing, scales effortlessly.
2. **Choose EventBridge:**
   - Reacting to **AWS infra events** (ECR push, ECS crash), SaaS webhooks, or **EventBridge Scheduler** firing cron triggers into SQS/Lambda without running a single `@Scheduled` lock (`ShedLock`)!
3. **Choose Amazon MSK (Kafka):**
   - You need **long-term event replay** (rebuilding a new Elasticsearch/ClickHouse read projection from 30 days of historical events), **Kafka Streams / Flink** stateful joins, **log compaction** (latest state per key), or high-throughput CDC pipelines via **Debezium**.
4. **Choose Kinesis Data Streams:**
   - Real-time AWS-native streaming analytics feeding **Kinesis Data Firehose -> S3 Parquet** or **AWS Lambda** clickstream aggregations without managing Kafka brokers/patches.

---

## 4. Failure Scenarios & Cost Traps
- **MSK Trap — Cross-AZ Replication Charges:** A 3-AZ Kafka cluster with `acks=all` + `min.insync.replicas=2` + consumers reading across AZs pays cross-AZ transfer on replication *and* consumer fetches! Enable **Kafka Rack Awareness (`client.rack`)** so consumers fetch from their local AZ replica.
- **Kinesis Trap — `ProvisionedThroughputExceededException`:** A single Kinesis shard caps at `1,000 records/s` or `1 MB/s`. A hot partition key saturates 1 shard even if the stream has 50 shards!
- **SQS FIFO Trap — Low `MessageGroupId` Cardinality:** Putting all messages into `MessageGroupId = "global"` serializes your entire fleet down to **1 consumer thread at a time**! Always set `MessageGroupId = orderId` or `customerId` so independent entities process in parallel.

---

## 5. Official References
- [Amazon MSK Developer Guide](https://docs.aws.amazon.com/msk/latest/developerguide/what-is-msk.html)
- [Choosing Event-Driven Messaging Services](https://docs.aws.amazon.com/prescriptive-guidance/latest/modernization-integrating-microservices/messaging.html)

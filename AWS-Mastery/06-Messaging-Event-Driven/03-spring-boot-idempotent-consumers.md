# 03. Spring Boot Idempotent Consumers & Lambda SQS Processing

## 1. The Problem
Because SQS Standard guarantees **at-least-once delivery** (and network glitches can interrupt `DeleteMessage`), your Spring Boot consumer **will receive duplicate messages** eventually. Without idempotency, a duplicate `OrderPaidEvent` sends two confirmation emails or deducts inventory twice.

---

## 2. Production Spring Boot + Spring Cloud AWS 3 (`@SqsListener`)

Add `io.awspring.cloud:spring-cloud-aws-starter-sqs`:

```yaml
# application-prod.yml
spring:
  cloud:
    aws:
      sqs:
        listener:
          max-concurrent-messages: 10
          max-messages-per-poll: 10
          poll-timeout: 20s           # Long polling!
```

### Idempotent Consumer Pattern (Atomic DB Deduplication)
```java
package com.example.aws.messaging;

import io.awspring.cloud.sqs.annotation.SqsListener;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.messaging.handler.annotation.Header;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
public class PaymentEventsConsumer {

    private final ProcessedMessageRepository processedRepo;
    private final InvoiceService invoiceService;

    public PaymentEventsConsumer(ProcessedMessageRepository processedRepo,
                                 InvoiceService invoiceService) {
        this.processedRepo = processedRepo;
        this.invoiceService = invoiceService;
    }

    // Spring Cloud AWS automatically deletes from SQS ONLY if this method returns normally!
    // If an exception is thrown, the message stays in SQS -> retried -> moved to DLQ after maxReceiveCount.
    @SqsListener("prod-payment-events-queue")
    @Transactional
    public void handlePaymentSucceeded(OrderPaidEvent event, @Header("id") UUID messageId) {
        try {
            // Table processed_messages(event_id UUID PRIMARY KEY, processed_at TIMESTAMPTZ)
            processedRepo.insertEventId(event.eventId());
        } catch (DataIntegrityViolationException duplicate) {
            // Already processed earlier — return cleanly so Spring deletes duplicate from SQS!
            return;
        }
        invoiceService.generateAndEmail(event.orderId());
    }

    public record OrderPaidEvent(UUID eventId, Long orderId, long amountCents) {}
}
```

---

## 3. Publishing Safely with AWS SDK v2 (`SqsClient`)
If publishing directly without Spring Cloud `SqsTemplate`:
```java
package com.example.aws.messaging;

import org.springframework.stereotype.Service;
import software.amazon.awssdk.services.sqs.SqsClient;
import software.amazon.awssdk.services.sqs.model.SendMessageRequest;

@Service
public class OrderEventPublisher {
    private final SqsClient sqsClient;

    public OrderEventPublisher(SqsClient sqsClient) { this.sqsClient = sqsClient; }

    public void publishFifo(String queueUrl, String orderId, String jsonPayload, String eventId) {
        sqsClient.sendMessage(SendMessageRequest.builder()
                .queueUrl(queueUrl)
                .messageBody(jsonPayload)
                .messageGroupId("order-" + orderId)       // Preserves per-order strict ordering
                .messageDeduplicationId(eventId)          // 5-min exact deduplication
                .build());
    }
}
```

---

## 4. AWS Lambda + SQS Batch Failure Gotcha
When an AWS Lambda function receives a batch of 10 SQS messages (`SQSEvent`) and message #7 fails:
- By default, throwing an exception fails **all 10 messages**, returning messages #1–#6 back to SQS too!
- **Fix:** Enable **`ReportBatchItemFailures`** on the Lambda Event Source Mapping and return `SQSBatchResponse` containing *only* `messageId` #7 so #1–#6 + #8–#10 are deleted cleanly!

---

## 5. Module 6 Hands-On Assignment & Knowledge Check
1. **Assignment:** In LocalStack (`SERVICES=sqs,sns`), create an SNS topic `orders-topic`, two SQS queues (`email-q`, `billing-q` + `billing-dlq` with `maxReceiveCount=2`), subscribe both queues to SNS, publish 1 message, and verify both queues receive it.
2. **Knowledge Check:**
   - *Why must SQS `WaitTimeSeconds` be set to `20`?* -> Enables Long Polling, eliminating empty poll charges and reducing latency.
   - *What happens if a Spring listener takes 50 seconds when `VisibilityTimeout = 30s`?* -> SQS redelivers the message to another worker at 30s while the first worker is still running, causing duplicate processing (or `ReceiptHandle` expiration on delete).
   - *Why choose SQS+SNS over MSK for standard microservice async workflows?* -> Zero broker ops, `$0` idle cost, automatic Multi-AZ durability, and built-in DLQs without partition-count consumer limits.

---

## 6. Official References
- [Spring Cloud AWS SQS Reference](https://docs.awspring.io/spring-cloud-aws/docs/3.2.0/reference/html/index.html#sqs-integration)
- [Lambda with SQS Partial Batch Failures](https://docs.aws.amazon.com/lambda/latest/dg/with-sqs.html#services-sqs-batchfailurereporting)

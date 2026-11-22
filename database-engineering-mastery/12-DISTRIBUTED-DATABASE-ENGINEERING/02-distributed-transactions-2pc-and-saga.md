# 02. Distributed Transactions: Two-Phase Commit (2PC) vs. The Saga Pattern

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Deconstruct the two phases of the **Two-Phase Commit (2PC)** protocol (Prepare and Commit).
- Explain why 2PC is an inherently **blocking protocol** that causes severe throughput degradation in microservice architectures.
- Implement the **Saga Pattern** to replace distributed locking with compensating transactions.
- Compare **Choreographed Sagas** (Kafka event-driven) with **Orchestrated Sagas** (Workflow engine / Temporal).
- Ensure strict **Idempotency** across distributed compensating actions.

---

## 2. Two-Phase Commit (2PC) Protocol

The Two-Phase Commit protocol guarantees atomic commit across multiple heterogeneous databases or nodes:

```mermaid
sequenceDiagram
    autonumber
    participant Coord as Transaction Coordinator
    participant P1 as Participant Node 1 (Postgres)
    participant P2 as Participant Node 2 (MySQL)

    Note over Coord,P2: Phase 1: Prepare Phase (Voting)
    Coord->>P1: PREPARE Transaction T1?
    Coord->>P2: PREPARE Transaction T1?
    P1->>P1: Acquire locks, write PREPARE record to WAL
    P2->>P2: Acquire locks, write PREPARE record to Redo
    P1-->>Coord: VOTE YES (Ready to commit)
    P2-->>Coord: VOTE YES (Ready to commit)

    Note over Coord,P2: Phase 2: Commit Phase (Execution)
    Coord->>Coord: Write COMMIT record to Coordinator Log
    Coord->>P1: COMMIT T1
    Coord->>P2: COMMIT T1
    P1->>P1: Finalize commit, release locks
    P2->>P2: Finalize commit, release locks
    P1-->>Coord: ACK
    P2-->>Coord: ACK
```

### The Fatal Flaw of 2PC: The Blocking Problem
What happens if the **Coordinator crashes** after Participant 1 and 2 vote `YES`, but before sending the `COMMIT` message?
- Participants have written `PREPARE` to disk.
- **They are holding physical row locks on tables!**
- Participants **CANNOT decide on their own** to abort or commit, because the coordinator might have already sent `COMMIT` to one node!
- The nodes remain **blocked**, holding row locks indefinitely until the coordinator restarts and recovers its disk log.
- *Result in Microservices*: Holding database locks across network boundaries cripples latency ($100\text{ms} - 500\text{ms}$) and exhausts connection pools.

---

## 3. The Saga Pattern: Non-Blocking Eventual Consistency

Instead of holding global database locks across services, a **Saga** breaks a distributed transaction into a series of **local ACID transactions**:
- Service A executes a local transaction and commits immediately ($T_1$).
- Service B executes its local transaction and commits immediately ($T_2$).
- If Service C fails ($T_3$), the Saga executes **Compensating Transactions** ($C_2, C_1$) in reverse order to roll back business state semantically!

```mermaid
flowchart TD
    subgraph HappyPath["Happy Path: Forward Execution"]
        T1["1. Order Service (T1)\nCreate Order (PENDING)"] --> T2["2. Payment Service (T2)\nCharge Credit Card"]
        T2 --> T3["3. Inventory Service (T3)\nReserve Warehouse Stock"]
        T3 --> Success["Order Status: COMPLETED!"]
    end

    subgraph RollbackPath["Failure at Step 3: Compensating Execution"]
        T3_Fail["3. Inventory Out of Stock! (FAIL)"] --> C2["Compensate C2 (Payment)\nRefund Credit Card!"]
        C2 --> C1["Compensate C1 (Order)\nMark Order CANCELLED!"]
    end
```

---

## 4. Saga Architectures: Choreography vs. Orchestration

```mermaid
flowchart TD
    subgraph Choreography["A. Choreography (Event-Driven via Kafka)"]
        O_Svc["Order Service"] -->|Event: OrderCreated| K1[("Kafka Topic")]
        K1 --> P_Svc["Payment Service"]
        P_Svc -->|Event: PaymentProcessed| K2[("Kafka Topic")]
        K2 --> I_Svc["Inventory Service"]
    end

    subgraph Orchestration["B. Orchestration (Central State Machine / Temporal)"]
        Orch["Saga Orchestrator\n(Temporal / Camunda / Spring StateMachine)"]
        Orch -->|1. Command: Create| S1["Order Service"]
        Orch -->|2. Command: Charge| S2["Payment Service"]
        Orch -->|3. Command: Reserve| S3["Inventory Service"]
        S3 -.->|Error: OutOfStock| Orch
        Orch -->|4. Compensate: Refund| S2
    end
```

| Dimension | Choreography (Kafka Events) | Orchestration (State Machine) |
| :--- | :--- | :--- |
| **Coupling** | Loose coupling; services react to events. | Centralized coordinator manages workflow. |
| **Complexity** | Becomes hard to trace and debug with $> 5$ steps (Spaghetti event chains). | Easy to monitor, visualize, and debug execution flow. |
| **Failure Recovery** | Requires complex compensating event listeners in each service. | Orchestrator explicitly invokes rollback endpoints. |
| **Best Use Case** | Simple 2–3 step workflows. | Complex multi-step business transactions (e.g. Flight + Hotel + Car booking). |

---

## 5. Engineering Idempotency in Sagas

In distributed event-driven systems, network retries make duplicate message delivery inevitable. Every compensating and forward operation **must be strictly idempotent**:

```sql
-- Idempotent Payment Deduction using Idempotency Key
INSERT INTO payment_transactions (idempotency_key, order_id, amount, status)
VALUES ('idemp-ord-98213-pay', 98213, 149.99, 'PROCESSED')
ON CONFLICT (idempotency_key) DO NOTHING;
```

If the Kafka consumer re-delivers the `ProcessPayment` event, the unique constraint on `idempotency_key` prevents double-charging the customer!

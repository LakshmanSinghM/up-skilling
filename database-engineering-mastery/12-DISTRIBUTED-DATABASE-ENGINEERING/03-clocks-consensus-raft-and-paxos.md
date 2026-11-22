# 03. Distributed Clocks, Consensus Protocols: Raft & Paxos

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain why physical server clocks drift and why standard NTP cannot be trusted for distributed database ordering.
- Trace the evolution of distributed time: **Lamport Clocks**, **Vector Clocks**, **Hybrid Logical Clocks (HLC)**, and **Google TrueTime**.
- Deconstruct the **Raft Consensus Protocol**: Leader election, log replication, safety invariants, and quorum majorities.
- Explain how modern distributed SQL engines (CockroachDB, YugabyteDB) use Raft to achieve single-millisecond high availability and linearizable reads/writes.

---

## 2. The Physics of Time: Why Clocks Lie

Every computer contains a physical quartz clock oscillator. Due to temperature changes, voltage fluctuation, and component aging:
- Clocks drift by several seconds per week (**Clock Drift**).
- **Network Time Protocol (NTP)** synchronizes servers over the internet, but network jitter leaves clocks out of sync by **$5\text{ ms to } 250\text{ ms}$**.
- NTP servers can also execute "clock stepping" (jumping backwards in time!), which corrupts database timestamp-based sorting.

```mermaid
flowchart TD
    subgraph Drift["The Clock Skew Danger"]
        S1["Server 1 (Physical Time: 12:00:00.010)\nWrites row: UPDATE balance = 100"]
        S2["Server 2 (Physical Time: 12:00:00.002 - Clock is 8ms behind!)\nWrites row: UPDATE balance = 200"]
        S1 -->|"If database uses Last-Write-Wins (LWW) by timestamp"| Conflict["Server 1's write is kept, Server 2's write is OVERWRITTEN,\neven though Server 2 happened LATER in reality!"]
    end
```

---

## 3. Distributed Clocks: From Lamport to TrueTime

```mermaid
flowchart LR
    Lamport["1. Lamport Timestamps (1978)\nMonotonic counter incremented on events.\nPartial ordering: A -> B."]
    Vector["2. Vector Clocks (1988)\nVector array across N nodes.\nDetects concurrent conflicting writes."]
    HLC["3. Hybrid Logical Clocks - HLC (2014)\nCombines physical NTP time + logical counter.\nUsed in CockroachDB & YugabyteDB."]
    TrueTime["4. Google TrueTime (Spanner)\nGPS receivers + Atomic clocks in datacenters.\nReturns time interval [earliest, latest] with bounded error ε < 7ms."]

    Lamport --> Vector --> HLC --> TrueTime
```

### Google Spanner's Commit-Wait Rule:
Google TrueTime provides an API: `TT.now() = [t.earliest, t.latest]`, with an uncertainty bound $\epsilon \approx 1\text{ms} - 7\text{ms}$.
- To achieve global linearizable transactions without talking to a central coordinator:
- When a transaction commits at time $t$, Spanner **waits for $2\epsilon$ time before returning to the client** (**Commit Wait**).
- This guarantees that no subsequent transaction anywhere on Earth can ever receive a timestamp earlier than $t$!

---

## 4. The Raft Consensus Protocol

Raft is the state-machine replication protocol powering modern distributed databases (CockroachDB, TiDB, etcd, Consul).

```mermaid
stateDiagram-v2
    [*] --> Follower: Node starts up
    Follower --> Candidate: Election Timeout expires (no heartbeat received)
    Candidate --> Candidate: Split vote / Timeout (Start new election term)
    Candidate --> Leader: Receives votes from Majority (N/2 + 1)
    Leader --> Follower: Discovers higher term or loses majority
```

### The 3 Core Raft Mechanisms:

#### A. Leader Election:
1. Every node begins as a **Follower**.
2. If a follower receives no heartbeat within a **Randomized Election Timeout** ($150\text{ms} - 300\text{ms}$), it transitions to **Candidate**, increments its `term`, votes for itself, and sends `RequestVote` RPCs to all peers.
3. If it secures votes from a **Quorum Majority** ($Q = \lfloor N/2 \rfloor + 1$):
   - In a 3-node cluster: $3/2 + 1 = 2$ nodes required.
   - In a 5-node cluster: $5/2 + 1 = 3$ nodes required.
4. It becomes the **Leader** and immediately begins sending periodic `AppendEntries` heartbeats to suppress new elections.

#### B. Log Replication:
1. Client sends write command to the Leader.
2. Leader appends command to its own log.
3. Leader broadcasts `AppendEntries` RPCs to all followers.
4. Once the majority of followers have written the entry to their disk logs, the Leader marks the entry as **Committed** and applies it to its local database state machine.
5. Leader responds with success to the client!

```mermaid
sequenceDiagram
    autonumber
    actor Client as Java Client
    participant L as Raft Leader (Node 1)
    participant F2 as Follower (Node 2)
    participant F3 as Follower (Node 3)

    Client->>L: PUT /key/balance = 500
    L->>L: Append entry to local disk log
    par Broadcast AppendEntries
        L->>F2: AppendEntries (Index: 42, Term: 3)
        L->>F3: AppendEntries (Index: 42, Term: 3)
    end
    F2->>F2: Write to disk log
    F2-->>L: ACK (Entry accepted)
    Note over L: Quorum Reached (2 out of 3 ACKs!)
    L->>L: Apply to State Machine (Commit Index = 42)
    L-->>Client: Success! (200 OK)
    F3->>F3: Write to disk log
    F3-->>L: ACK
```

#### C. Raft Safety Guarantee:
- A candidate can **never** be elected leader unless its log is at least as up-to-date as the majority of voters (**Election Restriction**).
- This guarantees that an elected leader already contains every single committed log entry from all past terms!

---

## 5. Summary & Key Takeaways
1. Physical time is unreliable across distributed nodes due to hardware clock drift and NTP variance.
2. Hybrid Logical Clocks (HLC) bound physical drift while providing causal ordering for CockroachDB and YugabyteDB.
3. Raft achieves linearizable consensus by electing a single leader via majority quorum ($N/2 + 1$), replicating logs contiguously, and enforcing leader completeness.

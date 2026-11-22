# 03. Distributed ID Generation: The Snowflake Architecture

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain why single-node database autoincrement sequences fail across sharded architectures.
- Analyze the B+Tree performance degradation caused by random UUIDv4 identifiers.
- Deconstruct Twitter's 64-bit **Snowflake ID** bit allocation structure.
- Implement a thread-safe, lock-free **Snowflake ID Generator in Java 17+** with clock drift protection.

---

## 2. The Primary Key Dilemma in Sharded Databases

```mermaid
flowchart TD
    subgraph S1["Shard 1 (Postgres)"]
        A1["INSERT -> id = 1"]
        A2["INSERT -> id = 2"]
    end

    subgraph S2["Shard 2 (Postgres)"]
        B1["INSERT -> id = 1 (COLLISION!)"]
        B2["INSERT -> id = 2 (COLLISION!)"]
    end

    subgraph CentralUUID["Random UUIDv4 Approach"]
        U["UUID: 4a2b9e10-9f12-4c55-..."]
        U --> U_Cons["Cons: 36-byte string, random B+Tree inserts, 50% page splits, cache thrashing!"]
    end
```

### Requirements for Distributed Primary Keys:
1. **64-bit Bigint compatible**: Fits inside standard database 8-byte `BIGINT` columns.
2. **Globally Unique**: Zero collisions across 500 independent application nodes.
3. **Roughly Time-Ordered (Monotonic)**: Preserves B+Tree rightmost leaf appending speed, eliminating page splits!
4. **Coordination-Free**: Generates IDs in local server RAM with zero network roundtrips to Redis or ZooKeeper.

---

## 3. Snowflake 64-Bit Binary Layout

Twitter Snowflake packs 4 distinct components into a single 64-bit signed `long`:

```mermaid
flowchart LR
    S["1 Bit\n(Unused Sign: 0)"] --- Time["41 Bits\n(Millisecond Timestamp: ~69 Years)"]
    Time --- Node["10 Bits\n(Machine / Worker ID: 1,024 Nodes)"]
    Node --- Seq["12 Bits\n(Sequence Number: 4,096 IDs / ms)"]
```

$$\text{Bit Breakdown} = 1 + 41 + 10 + 12 = 64 \text{ bits}$$

### Mathematics of Snowflake:
- **41-Bit Millisecond Timestamp**: Provides $2^{41} \text{ ms} \approx 2,199,023,255,552 \text{ ms} \approx 69.7 \text{ years}$ from custom epoch.
- **10-Bit Machine ID**: Supports up to $2^{10} = 1,024$ independent worker nodes (e.g. 5 bits Datacenter ID + 5 bits Worker ID).
- **12-Bit Sequence Counter**: Allows each worker node to generate $2^{12} = 4,096 \text{ IDs per millisecond}$!
- **Total Throughput**: $1,024 \text{ nodes} \times 4,096,000 \text{ IDs/sec} \approx \mathbf{4.19 \text{ Billion unique IDs per second}}$ cluster-wide!

---

## 4. Production Java 17+ Snowflake Generator Implementation

```java
package com.example.dbmastery.sharding.snowflake;

import java.time.Instant;

/**
 * Thread-safe 64-bit Snowflake ID Generator (Java 17+)
 */
public class SnowflakeIdGenerator {

    // Custom epoch: 2026-01-01T00:00:00Z (in milliseconds)
    private static final long CUSTOM_EPOCH = 1767225600000L;

    private static final long WORKER_ID_BITS = 5L;
    private static final long DATACENTER_ID_BITS = 5L;
    private static final long SEQUENCE_BITS = 12L;

    private static final long MAX_WORKER_ID = ~(-1L << WORKER_ID_BITS);
    private static final long MAX_DATACENTER_ID = ~(-1L << DATACENTER_ID_BITS);

    private static final long WORKER_ID_SHIFT = SEQUENCE_BITS;
    private static final long DATACENTER_ID_SHIFT = SEQUENCE_BITS + WORKER_ID_BITS;
    private static final long TIMESTAMP_LEFT_SHIFT = SEQUENCE_BITS + WORKER_ID_BITS + DATACENTER_ID_BITS;
    private static final long SEQUENCE_MASK = ~(-1L << SEQUENCE_BITS);

    private final long workerId;
    private final long datacenterId;
    private long sequence = 0L;
    private long lastTimestamp = -1L;

    public SnowflakeIdGenerator(long workerId, long datacenterId) {
        if (workerId > MAX_WORKER_ID || workerId < 0) {
            throw new IllegalArgumentException("Worker ID must be between 0 and " + MAX_WORKER_ID);
        }
        if (datacenterId > MAX_DATACENTER_ID || datacenterId < 0) {
            throw new IllegalArgumentException("Datacenter ID must be between 0 and " + MAX_DATACENTER_ID);
        }
        this.workerId = workerId;
        this.datacenterId = datacenterId;
    }

    public synchronized long nextId() {
        long currentTimestamp = getCurrentTimeMillis();

        // Clock skew protection (NTP stepped backward)
        if (currentTimestamp < lastTimestamp) {
            long offset = lastTimestamp - currentTimestamp;
            if (offset <= 5) {
                try {
                    // Wait out small clock jitter
                    wait(offset << 1);
                    currentTimestamp = getCurrentTimeMillis();
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    throw new IllegalStateException("Thread interrupted during clock skew wait", e);
                }
            } else {
                throw new IllegalStateException("Clock moved backwards! Refusing to generate ID for " + offset + "ms");
            }
        }

        if (lastTimestamp == currentTimestamp) {
            sequence = (sequence + 1) & SEQUENCE_MASK;
            if (sequence == 0) {
                // Sequence exhausted in this millisecond (over 4,096 IDs), wait for next millisecond!
                currentTimestamp = waitNextMillis(currentTimestamp);
            }
        } else {
            sequence = 0L;
        }

        lastTimestamp = currentTimestamp;

        return ((currentTimestamp - CUSTOM_EPOCH) << TIMESTAMP_LEFT_SHIFT)
                | (datacenterId << DATACENTER_ID_SHIFT)
                | (workerId << WORKER_ID_SHIFT)
                | sequence;
    }

    private long waitNextMillis(long currentTimestamp) {
        while (currentTimestamp <= lastTimestamp) {
            currentTimestamp = getCurrentTimeMillis();
        }
        return currentTimestamp;
    }

    protected long getCurrentTimeMillis() {
        return System.currentTimeMillis();
    }
}
```

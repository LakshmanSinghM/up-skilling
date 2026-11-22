# 02. Apache Cassandra, DynamoDB & LSM-Tree Storage Internals

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Deconstruct the leaderless peer-to-peer ring architecture of **Apache Cassandra** and **Amazon DynamoDB**.
- Calculate and configure **Tunable Consistency** using the Quorum equation ($R + W > N$).
- Explain how the **Log-Structured Merge-Tree (LSM-Tree)** achieves $10\times$ higher write throughput than B+Trees by converting random disk I/O into sequential appends.
- Trace the read path through the **MemTable**, **Bloom Filters**, and **SSTables (Sorted String Tables)**.

---

## 2. Leaderless Architecture & Tunable Consistency

Unlike PostgreSQL or MySQL (which have a designated primary node), Cassandra uses a **leaderless peer-to-peer architecture**:
- A client can send reads or writes to **any node in the cluster** (which acts as the **Coordinator** for that request).
- Cluster state and node health are communicated continuously via the **Gossip Protocol**.

```mermaid
flowchart TD
    Client["Client Application"] --> Coord["Node 2 (Acts as Coordinator)"]
    Coord -->|Replicate Write| N1["Node 1 (Replica)"]
    Coord -->|Replicate Write| N2["Node 2 (Replica)"]
    Coord -->|Replicate Write| N3["Node 3 (Replica)"]
```

### The Tunable Consistency Equation
Given Replication Factor $N$ (e.g. 3 copies of each row):
- $W$ = Number of replicas that must acknowledge a write.
- $R$ = Number of replicas that must respond to a read.

$$\mathbf{R + W > N} \implies \text{Mathematically Guarantees Strong Consistency (Linearizability)}$$

- **Example**: If $N = 3$, setting $W = \text{QUORUM} (2)$ and $R = \text{QUORUM} (2)$:
  $$2 + 2 = 4 > 3$$
  The read set and write set are guaranteed to overlap on at least **one replica** containing the latest write!

---

## 3. The LSM-Tree Storage Engine: Writing at Wire Speed

Traditional B+Tree databases (Postgres/MySQL) update 8KB/16KB pages in-place. If an application executes 50,000 writes/sec across random primary keys, the storage controller is saturated by **random disk write I/O**.

**Log-Structured Merge-Trees (LSM-Trees)** solve this by making **all disk writes strictly sequential**:

```mermaid
flowchart TD
    Write["Incoming Write: PUT (Key: 'user_42', Balance: $500)"]
    
    subgraph RAM["In-Memory (Fast RAM)"]
        MemTable["MemTable\n(Sorted in-memory SkipList / Red-Black Tree)"]
    end

    subgraph Disk["Physical Disk (NVMe SSD)"]
        CommitLog[("CommitLog / WAL\n(Sequential append-only log on disk)")]
        
        subgraph SSTables["Immutable SSTables (Sorted String Tables)"]
            L0["Level 0 SSTable (Flushed MemTable)"]
            L1["Level 1 SSTables (Compacted & De-duplicated)"]
            L2["Level 2 SSTables"]
        end
    end

    Write --> CommitLog
    Write --> MemTable
    MemTable -->|"When MemTable reaches 64MB: Flush sequentially to disk"| L0
    L0 -->|"Background Compaction Thread"| L1
    L1 -->|"Background Compaction Thread"| L2
```

### The LSM Write Path:
1. Write is appended to the on-disk **CommitLog** sequentially for durability.
2. Value is inserted into the in-memory **MemTable** (kept sorted in RAM).
3. The database immediately acknowledges success to the client ($< 0.5\text{ms}$).
4. When the MemTable fills up (e.g. 64 MB), it is frozen and flushed to disk as a brand new, immutable **SSTable (Sorted String Table)**. **Zero random disk I/O!**

---

## 4. The LSM Read Path: Bloom Filters & Compaction

Because data is written to immutable SSTables, reading a row might require checking multiple SSTable files on disk:

```mermaid
flowchart LR
    Read["Read Key: 'user_42'"] --> M{"Is it in MemTable?"}
    M -- YES --> Return["Return instantly from RAM!"]
    M -- NO --> BF{"Check Bloom Filter\nin RAM"}
    BF -- NO ("Key definitely NOT in SSTable") --> Skip["Skip disk read entirely!"]
    BF -- YES ("Key PROBABLY in SSTable") --> DiskSeek["Read SSTable from Disk"]
```

### Key Acceleration Components:
1. **Bloom Filter**: A fast in-memory probabilistic data structure. If the Bloom filter returns `false`, the engine is $100\%$ certain the key is not in that SSTable file, avoiding useless disk reads.
2. **Compaction**: Background threads merge multiple smaller SSTables into larger ones (like merge sort), discarding obsolete overwritten versions and tombstones (deleted rows).

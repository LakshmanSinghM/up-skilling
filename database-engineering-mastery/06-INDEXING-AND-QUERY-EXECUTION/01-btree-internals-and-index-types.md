# 01. B+Tree Internals & Database Index Types

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Explain the physical storage constraints (block I/O, page size) that necessitate database indexes.
- Deconstruct B+Tree internal layout: root node, branch/internal nodes, leaf pages, fanout, and doubly-linked leaf chains.
- Contrast the storage architecture of **PostgreSQL Heap + Indexes (Tuple IDs / CTID)** with **MySQL InnoDB Clustered Indexes (Index-Organized Tables)**.
- Differentiate between B+Tree, Hash, GIN, GiST, and BRIN indexes, selecting the optimal structure for each workload.
- Calculate the tree height, page capacity, and I/O cost of an index seek.

---

## 2. The Physics of Storage: Why We Need Indexes

Disk storage (both spinning HDD and NVMe SSD) reads and writes data in fixed-size blocks (typically **8 KB in PostgreSQL** and **16 KB in MySQL InnoDB**).

Without an index, finding a single row inside a table of 10,000,000 rows requires a **Full Table Scan (Sequential Scan)**:
$$\text{Pages to read} = \frac{10,000,000 \times 200 \text{ bytes per row}}{8,192 \text{ bytes per page}} \approx 244,141 \text{ disk pages}$$
At typical SSD throughput, reading 244,000 pages takes seconds and completely evicts the operating system and database buffer cache.

With a **B+Tree Index**, finding that same row requires traversing from the root to the leaf:
$$\text{Height } h \approx \lceil \log_{\text{Fanout}} N \rceil \approx 3 \text{ to } 4 \text{ page reads (sub-millisecond)}$$

---

## 3. B+Tree Internal Data Structure

A **B+Tree (Balanced Tree)** is a self-balancing search tree where:
1. All leaf nodes reside at the exact same depth ($h$).
2. Keys are stored in sorted order.
3. Internal nodes contain only routing keys and child pointers (maximizing **Fanout**).
4. Leaf nodes contain keys plus pointers to actual table data, connected to sibling leaves via a **doubly-linked list** for $\mathcal{O}(1)$ sequential range scans.

```mermaid
flowchart TD
    subgraph RootNode["Root Node (Page 0) - Kept Permanently in RAM Buffer Pool"]
        R["[Key: 100 | Child: P1] [Key: 500 | Child: P2] [Key: 1000 | Child: P3]"]
    end

    subgraph InternalNodes["Level 1: Internal Routing Nodes"]
        I1["Page 1: [10..99]"]
        I2["Page 2: [100..499]"]
        I3["Page 3: [500..999]"]
    end

    subgraph LeafNodes["Level 2: Leaf Pages (Contains Data / Pointers)"]
        L1["Leaf Page 10\n[K: 10 -> TID]\n[K: 25 -> TID]"]
        L2["Leaf Page 11\n[K: 105 -> TID]\n[K: 150 -> TID]"]
        L3["Leaf Page 12\n[K: 520 -> TID]\n[K: 780 -> TID]"]
    end

    R -->|key < 100| I1
    R -->|100 <= key < 500| I2
    R -->|500 <= key < 1000| I3

    I1 --> L1
    I2 --> L2
    I3 --> L3

    L1 <== Doubly Linked List ==> L2
    L2 <== Doubly Linked List ==> L3
```

### Fanout and Tree Height Mathematics
- **Fanout ($B$)**: The number of child pointers an internal page can store.
  $$\text{Page Size} = 8,192 \text{ bytes}, \quad \text{Pointer} = 8 \text{ bytes}, \quad \text{Key (BIGINT)} = 8 \text{ bytes}$$
  $$\text{Fanout } B \approx \frac{8,192}{16} \approx 500 \text{ keys per page}$$
- **Capacity**:
  - Height 1 (Root only): up to 500 rows.
  - Height 2 (Root + Leaves): $500 \times 500 = 250,000$ rows.
  - Height 3 (Root + 1 Internal Level + Leaves): $500 \times 500 \times 500 = 125,000,000$ rows!
  - Height 4: $62.5 \text{ billion}$ rows!
*Result*: Even a 100-million row database table requires only **3 page lookups** to pinpoint any primary key. Because the root and internal levels are cached in RAM, locating a row takes **1 physical I/O** or **0 physical I/O (pure RAM seek)**.

---

## 4. Clustered Index (MySQL InnoDB) vs. Heap Table (PostgreSQL)

The single biggest architectural divergence between PostgreSQL and MySQL InnoDB lies in how table rows are physically bound to their indexes.

```mermaid
flowchart LR
    subgraph MySQL["MySQL InnoDB: Clustered Index"]
        M_PK["Primary Key B+Tree\n[Leaf Node CONTAINS the Entire Row Payload!]"]
        M_SEC["Secondary Index (e.g. Email)\nLeaf Node CONTAINS: [email, PK value]"]
        M_SEC -->|"Secondary Seek\n(Traverse PK Tree)"| M_PK
    end

    subgraph Postgres["PostgreSQL: Heap Storage"]
        PG_HEAP["Heap Table File\n[Pages storing unordered row tuples (TID: Page, Offset)]"]
        PG_PK["PK Index B+Tree\n[Leaf: Key -> TID(Page 4, Tuple 2)]"]
        PG_SEC["Secondary Index\n[Leaf: Key -> TID(Page 4, Tuple 2)]"]
        PG_PK --> PG_HEAP
        PG_SEC --> PG_HEAP
    end
```

| Architectural Property | PostgreSQL | MySQL (InnoDB) |
| :--- | :--- | :--- |
| **Primary Storage Model** | **Heap Table**: Rows stored unordered in data pages. | **Clustered Index**: Table data is physically ordered by the Primary Key inside the PK B+Tree leaves. |
| **Leaf Page Contents** | Tuple ID pointer (`TID`: Page Number + Line Pointer Offset). | The complete row payload (all columns). |
| **Secondary Index Pointer** | Points directly to the Heap `TID`. | Points to the **Primary Key value**. |
| **Secondary Index Lookup** | Index Seek $\rightarrow$ Read Heap Block directly. | Index Seek $\rightarrow$ Read PK value $\rightarrow$ Traverse PK B+Tree (**Index Double Seek / Bookmark Lookup**). |
| **Row Insertion Impact** | Fast append to any heap block with free space. | Must be slotted into sorted PK order; causes **B+Tree page splits** if inserted randomly (e.g., UUIDs). |
| **Row Update Impact** | Creates a new tuple version in the heap (MVCC) + updates all secondary indexes (unless HOT occurs). | In-place update if row length fits; secondary indexes unaffected unless indexed column changed. |

---

## 5. Specialized Database Index Types

While B+Tree handles $>90\%$ of relational queries, PostgreSQL provides specialized storage trees for unstructured, geometric, and massive append-only datasets:

### A. Hash Indexes
- **Algorithm**: $O(1)$ constant time lookup based on an in-memory or on-disk hash table.
- **Supported Operations**: Only `=` equality checks. Cannot do range queries (`<`, `>`, `BETWEEN`), sorting (`ORDER BY`), or prefix lookups (`LIKE 'abc%'`).
- **Use Case**: Very long string tokens, session IDs where only exact equality is searched.

### B. GIN (Generalized Inverted Index)
- **Algorithm**: Inverted index mapping element values (keys inside JSONB, elements of an array, lexemes in text) to posting lists of row IDs.
- **Supported Operations**: Array containment (`@>`), JSONB key/path existence (`?`, `@>`), Full-Text Search (`@@`).
- **Use Case**: Indexing tags, JSONB documents, and catalog attributes.

### C. GiST (Generalized Search Tree)
- **Algorithm**: Balanced tree structure that indexes hierarchical bounding boxes (R-Tree style).
- **Supported Operations**: Geometric intersections (`&&`), spatial proximity (`<->`), range overlaps (`&&` with `tstzrange`).
- **Use Case**: PostGIS geographical coordinates, temporal range reservations without overlap (`EXCLUDE USING gist`).

### D. BRIN (Block Range Index)
- **Algorithm**: Stores only the `MIN` and `MAX` value of a column for physical chunks of pages (ranges of 128 disk blocks).
- **Size Comparison**: A B+Tree on 1 billion rows may take 30 GB. A BRIN index on the same table takes **500 KB**!
- **Supported Operations**: Efficient only if the table is physically sorted on disk by the indexed column (e.g., append-only `created_at` timestamps or autoincrement IDs).

---

## 6. PostgreSQL Implementation: Creating and Verifying Index Types

```sql
-- 1. Standard B+Tree (Default)
CREATE INDEX idx_users_email ON users(email);

-- 2. Hash Index (Equality only, smaller index size for wide string values)
CREATE INDEX idx_sessions_token ON user_sessions USING hash(session_token);

-- 3. GIN Index on JSONB document
CREATE INDEX idx_products_attributes ON products USING gin(attributes jsonb_path_ops);

-- 4. BRIN Index for 500-million row append-only audit log
CREATE INDEX idx_audit_log_created ON audit_log USING brin(created_at) WITH (pages_per_range = 64);
```

---

## 7. MySQL InnoDB Implementation

```sql
-- 1. Standard B+Tree Clustered Primary Key
ALTER TABLE users ADD PRIMARY KEY (user_id);

-- 2. Secondary B+Tree Index (Contains user_id implicitly)
CREATE INDEX idx_users_email ON users(email);

-- 3. Full-Text Inverted Index (MySQL equivalent of GIN lexeme search)
CREATE FULLTEXT INDEX idx_articles_content ON articles(title, body);
```

---

## 8. Java / Spring Boot 3 JPA Integration

In Spring Boot 3 (Hibernate 6+), indexes are declared at the entity level via the `@Table` annotation:

```java
package com.example.dbmastery.indexing.domain;

import jakarta.persistence.*;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;
import java.time.Instant;
import java.util.Map;

@Entity
@Table(
    name = "customer_events",
    indexes = {
        @Index(name = "idx_events_customer_created", columnList = "customer_id, created_at DESC"),
        @Index(name = "idx_events_status", columnList = "status")
    }
)
public class CustomerEvent {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "customer_id", nullable = false)
    private Long customerId;

    @Column(name = "status", nullable = false, length = 32)
    private String status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "event_payload", columnDefinition = "jsonb")
    private Map<String, Object> eventPayload;

    // Default constructor & getters/setters omitted for brevity
}
```

---

## 9. Performance & Write Amplification Cost

Every index is not free. When an `INSERT`, `UPDATE`, or `DELETE` executes:
1. The database must insert the record into the base table.
2. The database must traverse and write into **every single secondary index tree**.
3. If an index leaf page is full (100% capacity), the engine must perform a **Page Split**: allocate a new 8KB/16KB page, copy 50% of the keys, update parent routing keys, and write double the WAL (Write-Ahead Log) records.

> [!WARNING]
> **Over-Indexing Rule of Thumb**: For high-write OLTP tables ($> 2,000 \text{ writes/sec}$), maintain no more than **3 to 5 indexes**. Every unnecessary index doubles disk I/O, consumes buffer pool RAM, and creates index fragmentation.

---

## 10. Summary & Key Takeaways
1. B+Tree internal nodes store routing keys; leaf nodes store data/pointers and are chained via doubly-linked lists for fast range scans.
2. PostgreSQL uses an unordered heap table with Tuple IDs (TID), whereas MySQL InnoDB uses an Index-Organized Table (Clustered Index on Primary Key).
3. In MySQL, secondary index lookups perform a double-seek (secondary index $\rightarrow$ PK tree $\rightarrow$ row).
4. Use GIN for JSONB and arrays, BRIN for massive sequential time-series logs, and B+Tree for general OLTP workloads.

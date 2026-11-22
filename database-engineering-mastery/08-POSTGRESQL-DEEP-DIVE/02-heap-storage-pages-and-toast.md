# 02. PostgreSQL Heap Storage, Slotted Pages & TOAST Internals

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Map database tables and indexes to their physical operating system files inside `$PGDATA/base/`.
- Deconstruct the byte-level architecture of an **8 KB Slotted Page**.
- Explain every field in the 23-byte **`HeapTupleHeaderData`** (`xmin`, `xmax`, `ctid`, `infomask`).
- Explain the four **TOAST** storage strategies (`PLAIN`, `EXTENDED`, `EXTERNAL`, `MAIN`) and how out-of-line storage prevents I/O degradation.
- Inspect raw pages using the `pageinspect` PostgreSQL extension.

---

## 2. Physical Storage on Disk: The RelFilenode

In PostgreSQL, every database, table, and index maps directly to directory paths and files on the operating system filesystem:
```text
$PGDATA/
  ├── base/
  │   ├── 16384/            <-- Database OID (pg_database)
  │   │   ├── 26500         <-- Table main fork file (1 GB max per file segment)
  │   │   ├── 26500.1       <-- Second 1 GB segment if table exceeds 1 GB
  │   │   ├── 26500_fsm     <-- Free Space Map (tracks pages with room for new tuples)
  │   │   └── 26500_vm      <-- Visibility Map (tracks pages where all tuples are frozen/visible)
  ├── pg_wal/               <-- 16 MB Write-Ahead Log segment files
  └── global/               <-- Cluster-wide catalog tables (shared users, roles)
```

To find the physical OS file for any table:
```sql
SELECT pg_relation_filepath('customers');
-- Output: base/16384/26500
```

---

## 3. The 8 KB Slotted Page Anatomy

Every PostgreSQL table data file is broken into contiguous **8,192-byte pages (blocks)**. PostgreSQL manages tuple variable lengths using a **Slotted Page** architecture:

```mermaid
flowchart TD
    subgraph SlottedPage["PostgreSQL 8 KB (8192 Bytes) Slotted Page"]
        H["PageHeaderData (24 Bytes)\n[LSN, Checksum, pd_lower, pd_upper, pd_special]"]
        LP["Line Pointers / Item IDs (4 Bytes each)\n[Pointer 1 (Offset, Length)] -> grows DOWNWARD\n[Pointer 2 (Offset, Length)]\n[Pointer 3 (Offset, Length)]"]
        FREE["Free Space Gap (pd_lower to pd_upper)"]
        T3["Tuple 3 (User Data + Header) -> grows UPWARD"]
        T2["Tuple 2 (User Data + Header)"]
        T1["Tuple 1 (User Data + Header)"]
        SPEC["Special Space (0 bytes in Heap, used in Indexes)"]
    end

    H --> LP
    LP --> FREE
    FREE --> T3
    T3 --> T2
    T2 --> T1
    T1 --> SPEC
```

### Why Slotted Pages?
1. **Stable Addressing (`TID / CTID`)**: A tuple identifier is `(Block_Number, Offset_Number)` (e.g., `(4, 2)` means Page 4, Line Pointer 2).
2. Even if tuples are shifted inside the page to defragment space, **Line Pointer 2 remains at the exact same byte offset (32 bytes from start of page)**! Indexes only store the `(Block, Line_Pointer)` and never need updating when internal row defragmentation occurs.

---

## 4. `HeapTupleHeaderData` Byte Breakdown

Every row stored in a table page has a mandatory **23-byte header** before the user's column data begins:

| Byte Offset | Field Name | Data Type | Description |
| :--- | :--- | :--- | :--- |
| **0 - 3** | `t_xmin` | `TransactionId` (4 bytes) | Transaction ID that inserted this tuple version. |
| **4 - 7** | `t_xmax` | `TransactionId` (4 bytes) | Transaction ID that deleted/updated this tuple version (0 if current). |
| **8 - 11** | `t_cid` / `t_xvac` | `CommandId` (4 bytes) | Command counter within the inserting transaction. |
| **12 - 17** | `t_ctid` | `ItemPointerData` (6 bytes) | Physical pointer `(Block, Offset)` to current or newer version of this tuple. |
| **18 - 19** | `t_infomask2` | `uint16` (2 bytes) | Number of attributes (11 bits) + flags (`HEAP_KEYS_UPDATED`, `HEAP_HOT_UPDATED`). |
| **20 - 21** | `t_infomask` | `uint16` (2 bytes) | Visibility flags (`COMMITTED`, `ABORTED`, `XMIN_FROZEN`, `HAS_NULL`). |
| **22** | `t_hoff` | `uint8` (1 byte) | Header offset (size of header including optional NULL bitmap). |
| **23+** | **Null Bitmap** | Dynamic | Bitmask tracking which nullable columns contain NULL values. |

---

## 5. TOAST: The Oversized-Attribute Storage Technique

Because a PostgreSQL page is fixed at 8 KB and tuples cannot span across pages, storing a 2 MB JSON document, image `bytea`, or long `TEXT` directly in the page would break the engine.

PostgreSQL solves this with **TOAST**:
- **Trigger Threshold**: When a tuple exceeds `TOAST_TUPLE_THRESHOLD` (typically **2,048 bytes** / $\frac{1}{4}$ of a page), the engine engages TOAST.
- Compression: First, it compresses wide columns using LZ4 or PGLZ.
- Out-of-Line Slicing: If still too large, it moves the column data out of the main heap table into a dedicated auxiliary **TOAST table** (`pg_toast_<table_oid>`).
- Inline Pointer: The main table row retains only an **18-byte TOAST pointer** (`chunk_id`, raw size, compressed size).

```mermaid
flowchart LR
    subgraph MainTable["Main Table Page (8KB)"]
        R1["Row 101\n[id: 101, title: 'Guide', body: TOAST Pointer (18 bytes)]"]
    end

    subgraph ToastTable["Dedicated TOAST Table (pg_toast_16500)"]
        C1["Chunk 0: [toast_id: 99, seq: 0, data: 2KB slice]"]
        C2["Chunk 1: [toast_id: 99, seq: 1, data: 2KB slice]"]
        C3["Chunk 2: [toast_id: 99, seq: 2, data: 1.2KB slice]"]
    end

    R1 -->|"toast_id = 99"| C1
    C1 --- C2 --- C3
```

### The 4 TOAST Storage Strategies:
1. **`PLAIN`**: Disallows compression and out-of-line storage. Used for fixed-width primitives (`INTEGER`, `BIGINT`, `TIMESTAMP`).
2. **`EXTENDED`** (Default for `TEXT`, `VARCHAR`, `JSONB`): Allows both compression and out-of-line chunking.
3. **`EXTERNAL`**: Allows out-of-line chunking **without compression**. Ideal for pre-compressed payloads like JPEGs or MP4s to save CPU cycles.
4. **`MAIN`**: Compresses inline, but moves out-of-line only as a last resort if page capacity is exhausted.

### Huge Performance Advantage:
When executing:
```sql
SELECT id, title FROM articles WHERE status = 'PUBLISHED';
```
PostgreSQL streams main heap pages **without touching the TOAST table at all**! Millisecond responses are preserved even if each article contains a 10 MB text payload.

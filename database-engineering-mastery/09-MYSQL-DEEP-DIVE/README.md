# Module 09: MySQL InnoDB Internals Deep Dive

Welcome to **Module 09: MySQL InnoDB Deep Dive**. This module explores the storage architecture, transaction logging, and locking engine of MySQL 8.4 LTS / 8.0.

---

## 📑 Planned Syllabus & Learning Sequence
1. **MySQL Server Architecture:** Connection manager, SQL interface, parser, optimizer, pluggable storage engine interface.
2. **InnoDB Storage Architecture:** 16KB pages, tablespaces (`.ibd`), extents, segments.
3. **InnoDB Memory Structures:** Buffer Pool (LRU list, Flush list, Free list), Change Buffer, Adaptive Hash Index, Log Buffer.
4. **InnoDB Durability & Logging:** Redo Log (`ib_logfile`), Undo Log segments (Rollback segments), Binary Log (Binlog), Doublewrite Buffer.
5. **InnoDB Clustered Index & Secondary Indexes:** Physical layout, Primary key clustering, Secondary index pointer structure (Bookmark lookup).
6. **InnoDB Locking Engine:** Record locks, Gap locks, Next-Key locks, Insert Intention locks.
7. **Replication Mechanics:** GTID (Global Transaction Identifiers), asynchronous vs. semi-synchronous replication.

# Module 17: Replication & High Availability

Welcome to **Module 17: Replication & High Availability**. This module provides an exhaustive deep dive into database replication topologies, failover mechanics, and disaster recovery.

---

## 📑 Planned Syllabus & Learning Sequence
1. **Replication Models:** Primary-Replica architecture, Asynchronous, Synchronous, Semi-Synchronous replication.
2. **PostgreSQL Replication:** Physical Streaming Replication (WAL), Hot Standby, Logical Replication, Replication Slots, monitoring lag (`pg_stat_replication`).
3. **MySQL Replication:** Binlog replication, GTID (Global Transaction Identifiers), Semi-sync replication, Group Replication, InnoDB Cluster.
4. **High Availability & Failover:** Automatic failover (Patroni, Orchestrator), manual failover, replica promotion, split-brain scenarios and quorum fences.
5. **Consistency & Lag:** Replication lag, Read-your-writes consistency, causal consistency, RPO (Recovery Point Objective) and RTO (Recovery Time Objective).

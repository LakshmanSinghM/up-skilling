# Module 17: Replication & High Availability — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Diagnosing Replication Slot Disk Exhaustion
A primary PostgreSQL database suddenly runs out of disk space (`100% full`) and crashes. Upon inspection, the `pg_wal` directory contains 80 GB of unrecycled 16MB WAL segment files.
1. What database mechanism prevents PostgreSQL from deleting old WAL segments?
2. Write a SQL query to identify inactive replication slots holding WAL.
3. How do you safely remove the stuck slot?

#### Solution:
1. An inactive **Replication Slot**. When a standby replica crashes or disconnects without removing its replication slot, the primary keeps every WAL segment generated since the standby's last acknowledged LSN to prevent the replica from losing its place.
2. Query to inspect slots:
```sql
SELECT 
    slot_name,
    plugin,
    slot_type,
    active,
    pg_size_pretty(pg_wal_lsn_diff(pg_current_wal_lsn(), restart_lsn)) AS retained_wal_bytes
FROM pg_replication_slots
WHERE active = false;
```
3. Drop the inactive slot to allow autovacuum and checkpointer to clean the WAL directory:
```sql
SELECT pg_drop_replication_slot('abandoned_standby_slot');
```
*Best Practice*: In PostgreSQL 13+, set `max_slot_wal_keep_size = 10GB` to automatically invalidate slots if they hoard more than 10GB of WAL!

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: What is the difference between Synchronous and Semi-Synchronous replication, and why is Semi-Synchronous preferred in enterprise multi-AZ setups?
**Answer:**
- In **Synchronous Replication**, a commit on the primary blocks until **every single active replica** has written and flushed the transaction log. If any single replica stalls or experiences network packet drops, write operations on the primary freeze completely.
- In **Semi-Synchronous Replication**, the primary waits for **at least one** replica to acknowledge receiving and logging the event before confirming the commit to the client. Remaining replicas catch up asynchronously.
- Semi-synchronous is preferred because it guarantees $\text{RPO} \approx 0$ (if the primary dies, at least one replica contains all committed data) while preventing a single slow or offline replica from taking down write availability for the entire enterprise.

---

### Q2: What is Split-Brain during database failover and how does Patroni with etcd eliminate it?
**Answer:**
Split-Brain occurs during a network partition when two different database nodes both believe they are the primary master, accepting conflicting writes simultaneously and corrupting transaction logs beyond automatic repair.
Patroni eliminates split-brain by relying on a 3-node **etcd** consensus cluster:
1. Only the node holding the dynamic leader key lease in etcd is allowed to act as the primary.
2. The primary must continuously renew its lease every few seconds.
3. If a network partition cuts off the primary from etcd, its lease expires. The surviving majority partition in etcd elects a single standby as the new leader.
4. When the old primary detects its lease has expired, it immediately executes self-fencing: it demotes itself and shuts down PostgreSQL, ensuring two write masters can never exist concurrently.

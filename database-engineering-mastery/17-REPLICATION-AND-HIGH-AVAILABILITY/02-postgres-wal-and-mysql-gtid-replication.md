# 02. PostgreSQL Streaming Replication & MySQL GTID Replication

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Deconstruct the process architecture of **PostgreSQL Physical Streaming Replication** (`walsender`, `walreceiver`, `startup`).
- Explain the role of **Replication Slots** in preventing WAL recycling catastrophes.
- Monitor replication byte lag using **`pg_stat_replication`** and calculate lag in seconds.
- Configure **MySQL Global Transaction Identifiers (GTID)** and contrast them with legacy binlog coordinates.

---

## 2. PostgreSQL Physical Streaming Replication Internals

PostgreSQL physical streaming replication streams byte-for-byte WAL records from the primary server to one or more standbys:

```mermaid
sequenceDiagram
    autonumber
    participant App as Java Spring Boot Client
    participant Primary as PostgreSQL Primary
    participant WalSender as walsender Process (Primary)
    participant WalReceiver as walreceiver Process (Standby)
    participant Startup as Startup / Replay Process (Standby)

    App->>Primary: INSERT / UPDATE / DELETE
    Primary->>Primary: Write change to local WAL Buffer
    Primary->>WalSender: Stream WAL bytes over TCP (Port 5432)
    WalSender->>WalReceiver: Send WAL records
    WalReceiver->>WalReceiver: Flush records to Standby pg_wal
    WalReceiver-->>WalSender: ACK (flush_lsn confirmed)
    Startup->>Startup: Replay WAL pages into Standby Buffer Pool
    Note over Startup: Standby serves read-only queries (Hot Standby)!
```

### Why Physical Replication Slots are Mandatory:
- Normally, the Primary deletes or recycles old 16MB WAL segment files after checkpoints to prevent disk exhaustion (`max_wal_size`).
- If a Standby loses network connectivity for 2 hours, the Primary might recycle WAL files that the Standby has not yet received.
- When the Standby reconnects, it receives: `ERROR: requested WAL segment has already been removed`. Replication is permanently broken and requires re-cloning from scratch!
- **Replication Slots**: A physical replication slot instructs the Primary: **"Never delete any WAL segment until this specific standby confirms it has written it!"**
  ```sql
  -- On Primary:
  SELECT pg_create_physical_replication_slot('standby_slot_1');
  ```

---

## 3. Monitoring PostgreSQL Replication Lag

```sql
SELECT 
    client_addr AS replica_ip,
    application_name,
    state,
    sync_state,
    pg_wal_lsn_diff(pg_current_wal_lsn(), sent_lsn) AS bytes_pending_send,
    pg_wal_lsn_diff(sent_lsn, write_lsn) AS bytes_pending_write,
    pg_wal_lsn_diff(write_lsn, flush_lsn) AS bytes_pending_flush,
    pg_wal_lsn_diff(flush_lsn, replay_lsn) AS bytes_pending_replay,
    ROUND(pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) / 1024 / 1024, 2) AS total_lag_mb
FROM pg_stat_replication;
```

---

## 4. MySQL Replication & Global Transaction Identifiers (GTID)

In legacy MySQL, replication required configuring explicit file names and byte offsets:
`CHANGE MASTER TO MASTER_LOG_FILE='mysql-bin.000142', MASTER_LOG_POS=4821;`
If failover occurred, mapping file offsets across different replicas was extremely error-prone.

### The GTID Architecture (MySQL 8.0 / 8.4 LTS)
A **GTID** uniquely identifies every committed transaction cluster-wide:
$$\text{GTID} = \text{Server\_UUID} : \text{Sequence\_Number} \quad (\text{e.g. } \text{3E11FA47-71CA-11E1-9E33-C80AA9429562:1-1050})$$

```mermaid
flowchart LR
    subgraph Primary["MySQL Primary"]
        P_Bin["Binlog (GTID: 1051)"] --> P_Dump["Binlog Dump Thread"]
    end

    subgraph Replica["MySQL Replica"]
        R_IO["Slave I/O Thread"] --> R_Relay["Relay Log"]
        R_Relay --> R_SQL["Slave SQL / Worker Thread\nApplies GTID: 1051"]
    end

    P_Dump -->|Stream GTID Events| R_IO
```

### Failover with GTID: Auto-Positioning
When promoting a new master or pointing a replica to a new leader, you simply execute:
```sql
CHANGE REPLICATION SOURCE TO
  SOURCE_HOST='db-master-02.prod',
  SOURCE_USER='repl_user',
  SOURCE_PASSWORD='ReplPassword2026',
  SOURCE_AUTO_POSITION = 1;
START REPLICA;
```
MySQL compares the executed GTID sets (`gtid_executed`) between source and replica and automatically streams only the missing transactions!

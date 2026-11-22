# 03. Backup Engineering, Disaster Recovery & Point-In-Time Recovery (PITR)

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Formulate and meet service-level agreements for **Recovery Point Objective (RPO)** and **Recovery Time Objective (RTO)**.
- Differentiate between **Logical Backups** (`pg_dump`, `mysqldump`) and **Physical Backups** (`pg_basebackup`, Percona XtraBackup).
- Architect a continuous archiving pipeline for **Point-In-Time Recovery (PITR)** to restore a database to any exact second in time.
- Execute simulated disaster recovery drills to validate backup integrity.

---

## 2. Core Disaster Recovery Metrics: RPO vs. RTO

```mermaid
flowchart LR
    subgraph Timeline["Disaster Recovery Timeline"]
        LastBackup["Last Backup Point"] --- Incident(("DISASTER!\n(Hardware Failure / Accidental DROP TABLE)"))
        Incident --- Restored["Service Restored to Production"]
    end

    LastBackup -.->|Data Lost: RPO| Incident
    Incident -.->|Downtime: RTO| Restored
```

- **Recovery Point Objective (RPO)**: The maximum acceptable data loss measured in time.
  - *Example*: An RPO of 5 minutes means you can lose at most 5 minutes of committed transactions.
  - *Target for Financial Systems*: $\text{RPO} = 0$ (Zero data loss).
- **Recovery Time Objective (RTO)**: The maximum acceptable downtime before the database is back online.
  - *Example*: An RTO of 30 minutes means recovery must complete within 30 minutes.

---

## 3. Logical vs. Physical Backups Compared

| Dimension | Logical Backup (`pg_dump` / `mysqldump`) | Physical Backup (`pg_basebackup` / XtraBackup) |
| :--- | :--- | :--- |
| **Mechanism** | Reads rows via SQL engine and outputs text SQL statements (`INSERT INTO...`) or custom archive format. | Copies raw 8KB/16KB data pages directly from the disk filesystem. |
| **Backup Speed** | Slow; bounded by CPU, query planner, and SQL parsing. | **Fast**; bounded only by physical disk and network I/O speed. |
| **Restore Speed** | **Extremely Slow**; must reconstruct tables, re-insert every row, and **rebuild all indexes from scratch**! (A 500 GB dump can take 18 hours to restore). | **Instantaneous**; simply copies raw data files into `$PGDATA` and starts the database (takes minutes!). |
| **Point-In-Time Recovery**| Impossible (Restores only the exact static snapshot when dump ran). | **Supported natively** via WAL / Binlog replay. |
| **Portability** | High; can restore across different OS versions and minor/major DB versions. | Low; requires identical major version and matching OS architecture. |

---

## 4. Point-In-Time Recovery (PITR) Architecture

Suppose an engineer accidentally runs `DROP TABLE orders;` on Wednesday at `14:32:06 UTC`.
With PITR, you can restore the database to **Wednesday at `14:32:05 UTC`** (1 second before the drop!), recovering 100% of the data without losing other work:

```mermaid
flowchart TD
    BaseBackup["1. Sunday 00:00:00 UTC\nPhysical Base Backup (pg_basebackup)"] --> ColdDisk[("Cold Storage / Amazon S3")]
    WALStream["2. Continuous WAL Archiving\n(Every 16MB WAL segment shipped to S3 via pgBackRest / WAL-G)"] --> ColdDisk

    subgraph PITRRecovery["Disaster Recovery Process"]
        R1["1. Download Base Backup to new host"] --> R2["2. Configure target: recovery_target_time = '2026-03-25 14:32:05 UTC'"]
        R2 --> R3["3. PostgreSQL starts in Recovery Mode"]
        R3 --> R4["4. Engine streams and replays WAL segments from S3"]
        R4 --> R5["5. Stops at exact millisecond before DROP TABLE!"]
        R5 --> Online["6. Database Promoted to Live Primary!"]
    end

    ColdDisk --> R1
    ColdDisk --> R4
```

---

## 5. PostgreSQL PITR Implementation (PostgreSQL 16+)

### Step 1: Enable Continuous Archiving in `postgresql.conf`
```ini
archive_mode = on
archive_command = 'test ! -f /mnt/wal_archive/%f && cp %p /mnt/wal_archive/%f'
# In production, use pgBackRest or wal-g to stream compressed chunks directly to S3!
```

### Step 2: Take Base Backup
```bash
pg_basebackup -h localhost -p 5432 -U dba_admin -D /mnt/backups/base_2026_03_22 -Fp -Xs -P -v
```

### Step 3: Trigger Recovery to Specific Timestamp
1. Stop the PostgreSQL service.
2. Clear the corrupted `$PGDATA` directory and copy the base backup files into `$PGDATA`.
3. Create a signal file `recovery.signal` inside `$PGDATA`:
   ```bash
   touch $PGDATA/recovery.signal
   ```
4. Append recovery configuration to `postgresql.conf`:
   ```ini
   restore_command = 'cp /mnt/wal_archive/%f %p'
   recovery_target_time = '2026-03-25 14:32:05 UTC'
   recovery_target_action = 'promote' # Automatically promote to read-write once target reached
   ```
5. Start PostgreSQL:
   ```bash
   pg_ctl start -D $PGDATA
   ```
The database replays WAL segments sequentially, stops at `14:32:05 UTC`, removes `recovery.signal`, and opens for client traffic with zero data loss!

# Module 13: Database Security & Operations — Exercises & Interview Mastery

---

## 🎯 Practical Exercises

### Exercise 1: Hardening a PostgreSQL User Account
You are onboarding a new microservice `reporting-service`. It needs to read data from `orders` and `order_items`, but must be strictly prohibited from:
- Creating, altering, or dropping any table.
- Inserting, updating, or deleting any row.
- Accessing any other tables (e.g. `user_passwords`).
Write the full SQL script to configure this role and its permissions according to the principle of least privilege.

#### Solution:
```sql
-- 1. Create dedicated user
CREATE ROLE reporting_user WITH LOGIN PASSWORD 'Str0ng_R3p0rt_Pwd_2026' NOSUPERUSER NOCREATEDB;

-- 2. Grant schema access
GRANT USAGE ON SCHEMA public TO reporting_user;

-- 3. Revoke all default table permissions in public schema
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM reporting_user;

-- 4. Grant SELECT strictly on the two permitted tables
GRANT SELECT ON public.orders TO reporting_user;
GRANT SELECT ON public.order_items TO reporting_user;

-- Verify reporting_user cannot insert:
-- SET ROLE reporting_user;
-- INSERT INTO public.orders ... -> ERROR: permission denied for table orders
```

---

## 💼 Senior Database Architect Interview Questions & Answers

### Q1: Why are Prepared Statements mathematically immune to SQL injection attacks at the database wire-protocol level?
**Answer:**
Prepared statements separate query code from query data into two distinct wire-protocol network packets:
1. **Prepare Message**: The application sends the SQL query string with parameter placeholders (`$1`, `$2` or `?`). The database parser builds the Abstract Syntax Tree (AST), validates syntax, analyzes column types, and compiles an execution plan. The AST structure is frozen permanently.
2. **Bind & Execute Message**: The application sends the user inputs across the wire as raw typed byte buffers.
Because the parser and AST generator never re-evaluate the parameter values, user inputs cannot introduce new operators, clauses, or subqueries. An input containing `' OR '1'='1` is treated as a literal search string, making SQL injection impossible.

---

### Q2: How does Point-In-Time Recovery (PITR) work, and how does it prevent data loss if a DBA accidentally drops a table at 14:00?
**Answer:**
PITR combines a periodic **Physical Base Backup** (taken via `pg_basebackup` or Percona XtraBackup) with **Continuous WAL / Binlog Archiving**.
When a disaster occurs (e.g. a table is dropped at 14:00:15):
1. The DBA restores the previous night's base backup to a recovery server.
2. The DBA configures `recovery_target_time = '14:00:14'` (1 second prior to the drop command).
3. The database starts in recovery mode, fetches continuous WAL segments from cold storage (S3), and applies all transactions sequentially up to that exact microsecond.
4. The database stops recovery immediately before the `DROP TABLE` command, restores all valid data up to that instant, and promotes itself to an active read-write primary.

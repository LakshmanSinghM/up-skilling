# 01. Authentication, RBAC & Row-Level Security (RLS)

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Design a defense-in-depth **Role-Based Access Control (RBAC)** architecture adhering to the principle of least privilege.
- Secure database network ingress using **`pg_hba.conf`** and **SCRAM-SHA-256** authentication in PostgreSQL.
- Implement multi-tenant data isolation directly within the storage engine using PostgreSQL **Row-Level Security (RLS)**.
- Configure Mutual TLS (mTLS) client certificate authentication.

---

## 2. Production RBAC Architecture: Principle of Least Privilege

Never allow application services to connect as the database superuser (`postgres` or `root`). A compromised application could drop databases, read credentials, or disable logging.

```mermaid
flowchart TD
    subgraph Roles["Production RBAC Hierarchy"]
        Admin["Role: dba_admin\n(Full DDL, Superuser, Schema migrations)"]
        Migrator["Role: app_migration\n(Owner of tables, runs Flyway/Liquibase)"]
        AppRW["Role: app_readwrite\n(DML only: SELECT, INSERT, UPDATE, DELETE)"]
        AppRO["Role: app_readonly\n(Reporting/Analytics: SELECT only)"]
    end

    Migrator -->|Inherits DDL| AppRW
    AppRW -->|Inherits DML| AppRO
    AppRW -.->|Used by Spring Boot API Service| API["API Backend Pods"]
    AppRO -.->|Used by Read Replicas & BI| BI["BI / Reporting Pods"]
```

### PostgreSQL RBAC Implementation:
```sql
-- 1. Create Application Read-Write Role
CREATE ROLE app_readwrite WITH LOGIN PASSWORD 'Secr3t_P@ss_2026' NOSUPERUSER NOCREATEDB;

-- 2. Grant usage on schema
GRANT USAGE ON SCHEMA public TO app_readwrite;

-- 3. Grant DML only (Strictly NO DDL permissions!)
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_readwrite;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_readwrite;

-- 4. Ensure future tables created by migration automatically grant DML
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_readwrite;
```

---

## 3. Network Hardening & `pg_hba.conf`

PostgreSQL client authentication is controlled by Host-Based Authentication (`pg_hba.conf`). Reject unencrypted passwords and untrusted subnets:

```text
# TYPE  DATABASE        USER            ADDRESS                 METHOD
# Local administrative socket (Unix domain socket)
local   all             postgres                                peer

# Microservice VPC subnet only (Strict SCRAM-SHA-256 password hashing)
hostssl all             app_readwrite   10.100.0.0/16           scram-sha-256
hostssl all             app_readonly    10.100.0.0/16           scram-sha-256

# Reject all plaintext connections & unencrypted networks!
hostnossl all           all             0.0.0.0/0               reject
```

---

## 4. Multi-Tenant Isolation with Row-Level Security (RLS)

In SaaS applications, software bugs can accidentally query data belonging to another tenant (`WHERE tenant_id = ?` omitted by a developer).

PostgreSQL **Row-Level Security (RLS)** enforces tenant isolation at the database engine level, making cross-tenant data leakage physically impossible:

```mermaid
flowchart LR
    App["Java Spring Boot Service\n(Sets session: SET LOCAL app.current_tenant = 'tenant_42')"] --> DB["PostgreSQL Storage Engine"]
    DB --> RLS{"Row-Level Security Engine"}
    RLS -->|Permitted| Row1["Row (tenant_id = 'tenant_42')"]
    RLS -->|Silently Filtered Out!| Row2["Row (tenant_id = 'tenant_99')"]
```

### Implementation:
```sql
-- 1. Enable RLS on the table
ALTER TABLE customer_orders ENABLE ROW LEVEL SECURITY;

-- 2. Force RLS for all table owners and users
ALTER TABLE customer_orders FORCE ROW LEVEL SECURITY;

-- 3. Define the security policy
CREATE POLICY tenant_isolation_policy ON customer_orders
AS PERMISSIVE
FOR ALL
TO app_readwrite
USING (tenant_id = current_setting('app.current_tenant', true)::BIGINT)
WITH CHECK (tenant_id = current_setting('app.current_tenant', true)::BIGINT);
```

### Spring Boot 3 Integration via AOP:
```java
@Component
public class TenantAspect {

    private final DataSource dataSource;

    public TenantAspect(DataSource dataSource) {
        this.dataSource = dataSource;
    }

    // Intercepts repository calls and injects tenant session variable
    public void setDatabaseTenant(Long tenantId, Connection connection) throws SQLException {
        try (Statement stmt = connection.createStatement()) {
            stmt.execute("SET LOCAL app.current_tenant = '" + tenantId + "'");
        }
    }
}
```
*Result*: Even if a developer writes `SELECT * FROM customer_orders;`, PostgreSQL **only returns rows belonging to `tenant_42`**!

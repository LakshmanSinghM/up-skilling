# Case Study 06: Multi-Tenant Enterprise SaaS Platform

## 1. Tenancy Isolation Models Compared

| Model | Isolation | Connection & Migration Overhead | Cost at 10,000 Tenants | Best For |
|-------|-----------|--------------------------------|-----------------------|----------|
| **Database-per-Tenant** | Highest (physical DBs) | Very High (separate Hikari pools, N Flyway runs) | Prohibitively expensive | Strict regulated Enterprise (HIPAA/FedRAMP) |
| **Schema-per-Tenant** | High (PG schemas) | High (> 1,000 schemas bloats `pg_class` catalog) | Poor past ~500 tenants | B2B SaaS with 50–300 large customers |
| **Shared Schema + RLS (Row-Level Security)** | Logical (enforced by PG engine!) | **Lowest** (1 pool, 1 migration) | **Best** (scales to 100k+ tenants) | Modern high-scale B2B SaaS |

## 2. Shared Schema with PostgreSQL Row-Level Security (RLS)
Even if a Spring Boot developer forgets `WHERE tenant_id = ?` in a JPQL query, PostgreSQL RLS **enforces tenant isolation at the database kernel level**:

```sql
CREATE TABLE invoices (
    invoice_id  BIGSERIAL PRIMARY KEY,
    tenant_id   UUID NOT NULL,
    customer    VARCHAR(200) NOT NULL,
    amount      NUMERIC(12, 2) NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Always lead composite indexes with tenant_id!
CREATE INDEX idx_invoices_tenant_created ON invoices (tenant_id, created_at DESC);

-- Enable & force RLS (even for table owner if desired, or use non-superuser app role)
ALTER TABLE invoices ENABLE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation_policy ON invoices
    USING (tenant_id = NULLIF(current_setting('app.current_tenant', true), '')::UUID)
    WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant', true), '')::UUID);
```

## 3. Spring Boot 3 + PgBouncer Safe Tenant Context Propagation
Notice: in PgBouncer `transaction` pooling mode, session-level `SET app.current_tenant` would leak to the next tenant! **Always use `SET LOCAL`** inside `@Transactional` so PostgreSQL resets it automatically at `COMMIT`/`ROLLBACK`:

```java
package com.example.saas;

import jakarta.persistence.EntityManager;
import org.aspectj.lang.annotation.Aspect;
import org.aspectj.lang.annotation.Before;
import org.springframework.stereotype.Component;

import java.util.UUID;

@Aspect
@Component
public class TenantRlsAspect {

    private final EntityManager em;

    public TenantRlsAspect(EntityManager em) {
        this.em = em;
    }

    @Before("@within(org.springframework.transaction.annotation.Transactional) || @annotation(org.springframework.transaction.annotation.Transactional)")
    public void bindTenantToTransaction() {
        UUID tenantId = TenantContext.getCurrentTenant(); // from JWT / ThreadLocal / ScopedValue
        if (tenantId != null) {
            // SET LOCAL applies strictly to the current ACID transaction — safe with PgBouncer transaction mode!
            em.createNativeQuery("SELECT set_config('app.current_tenant', :tid, true)")
              .setParameter("tid", tenantId.toString())
              .getSingleResult();
        }
    }
}
```

## 4. Handling "Noisy Neighbor" Enterprise Tenants
- **Tiered Hybrid:** Keep 99% of SMB tenants in the shared RLS cluster, and route whales (1 giant tenant generating 40% of load) to a dedicated isolated PostgreSQL cluster via a `tenant_routing_table` cached in Redis.
- **Per-Tenant Rate Limiting:** Enforce token-bucket quotas in Redis + `statement_timeout = '10s'` per transaction so one tenant's heavy export cannot starve others.

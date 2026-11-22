# 03. Views, Materialized Views, Stored Procedures, and Triggers

---

## 1. Learning Objectives
By the end of this document, you will be able to:
- Compare standard Virtual Views with physically persisted **Materialized Views**.
- Execute zero-downtime concurrent refreshes on PostgreSQL Materialized Views (`REFRESH ... CONCURRENTLY`).
- Differentiate between Stored Procedures (transaction control) and User-Defined Functions (in-query computation).
- Build automated, tamper-evident audit logging triggers capturing `OLD` vs. `NEW` state transitions.
- Evaluate the architectural tradeoffs of running business logic inside database triggers vs. application services.

---

## 2. Views vs. Materialized Views

```mermaid
flowchart TD
    subgraph VirtualView["Standard Virtual View (No Storage)"]
        Client1["Query: SELECT * FROM active_customers_view"] --> Rewriter["Query Rewriter"]
        Rewriter --> Expanded["Executes: SELECT * FROM customers WHERE is_active = TRUE"]
        Expanded --> Scan["Runs full table query every time!"]
    end

    subgraph MatView["Materialized View (Persisted Cache on Disk)"]
        Client2["Query: SELECT * FROM monthly_sales_mv"] --> DirectRead["Reads directly from physical MV table! (1ms)"]
        Refresh["REFRESH MATERIALIZED VIEW CONCURRENTLY"] -.->|Async Batch Background Task| DirectRead
    end

    style VirtualView fill:#fff3e0,stroke:#f57c00,stroke-width:2px
    style MatView fill:#e8f5e9,stroke:#2e7d32,stroke-width:2px
```

---

## 3. PostgreSQL Materialized View with Concurrent Refresh

```sql
-- 1. Create expensive aggregated Materialized View
CREATE MATERIALIZED VIEW mv_daily_sales_summary AS
SELECT 
    DATE_TRUNC('day', placed_at) AS sale_date,
    COUNT(order_id) AS total_orders,
    SUM(total_amount) AS daily_revenue
FROM customer_orders
GROUP BY DATE_TRUNC('day', placed_at);

-- 2. MANDATORY: Create a UNIQUE index on the Materialized View
-- (Required for CONCURRENT refresh so readers are never blocked!)
CREATE UNIQUE INDEX idx_mv_daily_sales_date ON mv_daily_sales_summary (sale_date);

-- 3. Zero-downtime refresh: Readers continue reading the old snapshot without locks!
REFRESH MATERIALIZED VIEW CONCURRENTLY mv_daily_sales_summary;
```

---

## 4. Audit Logging Trigger: Tracking Row-Level Changes

```sql
CREATE TABLE audit_trail (
    audit_id BIGSERIAL PRIMARY KEY,
    table_name VARCHAR(50) NOT NULL,
    action_type VARCHAR(10) NOT NULL, -- 'INSERT', 'UPDATE', 'DELETE'
    record_id BIGINT NOT NULL,
    old_data JSONB,
    new_data JSONB,
    changed_by VARCHAR(100) NOT NULL DEFAULT CURRENT_USER,
    changed_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE OR REPLACE FUNCTION log_employee_changes()
RETURNS TRIGGER AS $$
BEGIN
    IF (TG_OP = 'UPDATE') THEN
        INSERT INTO audit_trail (table_name, action_type, record_id, old_data, new_data)
        VALUES ('staff_members', 'UPDATE', OLD.staff_id, to_jsonb(OLD), to_jsonb(NEW));
        RETURN NEW;
    ELSIF (TG_OP = 'DELETE') THEN
        INSERT INTO audit_trail (table_name, action_type, record_id, old_data, new_data)
        VALUES ('staff_members', 'DELETE', OLD.staff_id, to_jsonb(OLD), NULL);
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_audit_staff_members
AFTER UPDATE OR DELETE ON staff_members
FOR EACH ROW EXECUTE FUNCTION log_employee_changes();
```

---

## 5. Architectural Law: Why Business Logic in Triggers is Dangerous
While triggers are excellent for non-intrusive audit logging:
- **Hidden Side Effects:** Code executing in triggers is invisible to developers reading Java Spring Boot code, creating mysterious bugs during transactions.
- **Lock Contention:** Triggers execute synchronously inside the calling transaction's lock scope, prolonging lock hold times and increasing deadlock probability.
- **Horizontal Scaling Bottleneck:** Complex business processing inside triggers consumes database CPU, which is difficult and expensive to scale compared to stateless Spring Boot microservice instances.

---

## 6. Key Takeaways & Best Practices
- [x] Use Materialized Views for expensive analytical dashboards; always create a unique index to allow `CONCURRENT` refresh.
- [x] Reserve database triggers strictly for audit logging and change detection.
- [x] Keep business logic, validation, and domain state transitions in application services.

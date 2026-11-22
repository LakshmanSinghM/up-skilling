-- ============================================================================
-- MODULE 13: DATABASE SECURITY & OPERATIONS (POSTGRESQL 16+)
-- Role-Based Access Control (RBAC), Row-Level Security (RLS) & Column Obfuscation
-- ============================================================================

DROP SCHEMA IF EXISTS mod13_security CASCADE;
CREATE SCHEMA mod13_security;
SET search_path TO mod13_security;

-- ============================================================================
-- 1. SETUP BASE APPLICATION TABLES
-- ============================================================================

CREATE TABLE tenant_documents (
    doc_id      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tenant_id   BIGINT NOT NULL,
    title       VARCHAR(100) NOT NULL,
    payload     TEXT NOT NULL,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO tenant_documents (tenant_id, title, payload) VALUES
(1, 'Tenant 1 Strategy', 'Confidential financial model for Corp 1'),
(1, 'Tenant 1 Roadmap', 'Product architecture 2026'),
(2, 'Tenant 2 Patent', 'Cryptographic secret key material for Corp 2');

-- ============================================================================
-- 2. ROW-LEVEL SECURITY (RLS) MULTI-TENANCY DEMONSTRATION
-- ============================================================================

-- Enable RLS
ALTER TABLE tenant_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenant_documents FORCE ROW LEVEL SECURITY;

-- Create policy evaluating session variable app.current_tenant
CREATE POLICY tenant_isolation_policy ON tenant_documents
AS PERMISSIVE
FOR ALL
TO PUBLIC
USING (tenant_id = NULLIF(current_setting('app.current_tenant', true), '')::BIGINT)
WITH CHECK (tenant_id = NULLIF(current_setting('app.current_tenant', true), '')::BIGINT);

-- Test 1: Query without setting tenant (Returns 0 rows)
SELECT * FROM tenant_documents;

-- Test 2: Set tenant session context to Tenant 1
SET LOCAL app.current_tenant = '1';
SELECT * FROM tenant_documents; -- Only returns Tenant 1 rows!

-- Test 3: Attempt cross-tenant insert (Blocked by RLS policy!)
-- INSERT INTO tenant_documents (tenant_id, title, payload) VALUES (2, 'Malicious Hack', 'Sneaking data');
-- Result: ERROR: new row violates row-level security policy for table "tenant_documents"

-- Test 4: Set tenant session context to Tenant 2
SET LOCAL app.current_tenant = '2';
SELECT * FROM tenant_documents; -- Only returns Tenant 2 rows!

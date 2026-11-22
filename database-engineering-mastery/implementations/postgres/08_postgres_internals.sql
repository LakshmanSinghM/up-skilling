-- ============================================================================
-- MODULE 08: POSTGRESQL INTERNALS (POSTGRESQL 16+)
-- Inspecting System Catalogs, Bloat, TOAST Storage & Heap-Only Tuples (HOT)
-- ============================================================================

DROP SCHEMA IF EXISTS mod08_postgres_internals CASCADE;
CREATE SCHEMA mod08_postgres_internals;
SET search_path TO mod08_postgres_internals;

-- ============================================================================
-- 1. INSPECTING RELFILENODE & PHYSICAL FILEPATHS
-- ============================================================================

CREATE TABLE test_filenode (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    description TEXT
);

-- Find the physical OS disk path
SELECT 
    c.relname,
    c.relfilenode,
    pg_relation_filepath(c.oid) AS os_filepath,
    pg_size_pretty(pg_relation_size(c.oid)) AS table_size
FROM pg_class c
WHERE c.relname = 'test_filenode';

-- ============================================================================
-- 2. DEMONSTRATING TOAST (The Oversized-Attribute Storage Technique)
-- ============================================================================

CREATE TABLE toast_demo (
    id          BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    small_text  VARCHAR(100),
    large_doc   TEXT  -- Will trigger TOAST when > 2KB
);

-- Inspect TOAST table OID
SELECT 
    relname, 
    reltoastrelid::regclass AS toast_table_name
FROM pg_class 
WHERE relname = 'toast_demo';

-- Insert a 100 KB text string
INSERT INTO toast_demo (small_text, large_doc)
VALUES ('Short string', repeat('Enterprise PostgreSQL 16 Internals Deep Dive ', 2500));

-- Compare physical table size vs TOAST size
SELECT 
    pg_size_pretty(pg_relation_size('toast_demo')) AS main_heap_size,
    pg_size_pretty(pg_total_relation_size('toast_demo')) AS total_size_including_toast;

-- ============================================================================
-- 3. HEAP-ONLY TUPLE (HOT) VERIFICATION
-- ============================================================================

-- Create table with fillfactor = 70 (reserving 30% page space for in-page updates)
CREATE TABLE hot_demo (
    id          INTEGER PRIMARY KEY,
    status      VARCHAR(32),
    counter     INTEGER
) WITH (fillfactor = 70);

-- Note: We intentionally do NOT index 'counter' to permit HOT updates!
CREATE INDEX idx_hot_status ON hot_demo(status);

INSERT INTO hot_demo (id, status, counter) VALUES (1, 'ACTIVE', 0);

-- Check initial stats
SELECT n_tup_upd, n_tup_hot_upd 
FROM pg_stat_user_tables 
WHERE relname = 'hot_demo';

-- Perform 10 in-place updates
UPDATE hot_demo SET counter = counter + 1 WHERE id = 1;
UPDATE hot_demo SET counter = counter + 1 WHERE id = 1;
UPDATE hot_demo SET counter = counter + 1 WHERE id = 1;

-- Verify HOT updates incremented without index bloat
SELECT 
    relname,
    n_tup_upd AS total_updates,
    n_tup_hot_upd AS hot_updates,
    ROUND(100.0 * n_tup_hot_upd / NULLIF(n_tup_upd, 0), 2) AS hot_ratio_pct
FROM pg_stat_user_tables 
WHERE relname = 'hot_demo';

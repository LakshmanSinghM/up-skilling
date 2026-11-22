-- ============================================================================
-- MODULE 11: DATABASE PERFORMANCE & OPTIMIZATION (MYSQL 8.4 LTS)
-- Profiling Queries with sys.statement_analysis & Inspecting Table I/O
-- ============================================================================

-- ============================================================================
-- 1. INSPECT TOP 5 STATEMENTS BY TOTAL LATENCY (SYS SCHEMA)
-- ============================================================================

SELECT 
    query,
    exec_count,
    total_latency,
    max_latency,
    avg_latency,
    rows_examined,
    rows_sent,
    ROUND(rows_examined / NULLIF(rows_sent, 0), 2) AS scan_to_return_ratio
FROM sys.statement_analysis
WHERE query NOT LIKE '%statement_analysis%'
ORDER BY total_latency DESC
LIMIT 5;

-- ============================================================================
-- 2. IDENTIFY TABLES SUFFERING FROM FULL TABLE SCANS
-- ============================================================================

SELECT 
    object_schema,
    object_name AS table_name,
    count_read,
    count_write,
    count_fetch,
    count_insert,
    count_update,
    count_delete
FROM performance_schema.table_io_waits_summary_by_table
WHERE object_schema NOT IN ('mysql', 'performance_schema', 'sys', 'information_schema')
ORDER BY count_read DESC
LIMIT 10;

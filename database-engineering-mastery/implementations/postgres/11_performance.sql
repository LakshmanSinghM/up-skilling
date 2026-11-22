-- ============================================================================
-- MODULE 11: DATABASE PERFORMANCE & OPTIMIZATION (POSTGRESQL 16+)
-- Benchmarking pg_stat_statements, Cache Hit Ratios & Buffer Pool Inspection
-- ============================================================================

DROP SCHEMA IF EXISTS mod11_performance CASCADE;
CREATE SCHEMA mod11_performance;
SET search_path TO mod11_performance;

-- Enable the query telemetry extension
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

-- ============================================================================
-- 1. INSPECT GLOBAL CACHE HIT RATIO
-- Target: Should be > 99% in production OLTP workloads
-- ============================================================================

SELECT 
    'Database Buffer Pool Hit Ratio' AS metric,
    ROUND(
        (sum(heap_blks_hit) - sum(heap_blks_read)) / NULLIF(sum(heap_blks_hit)::numeric, 0) * 100, 
        2
    ) AS buffer_hit_percentage
FROM pg_statio_user_tables;

-- ============================================================================
-- 2. QUERY TOP 5 TIME-CONSUMING STATEMENTS IN PG_STAT_STATEMENTS
-- ============================================================================

SELECT 
    queryid,
    ROUND(total_exec_time::numeric, 2) AS total_time_ms,
    calls,
    ROUND(mean_exec_time::numeric, 2) AS mean_time_ms,
    ROUND((100.0 * shared_blks_hit / NULLIF(shared_blks_hit + shared_blks_read, 0))::numeric, 2) AS cache_hit_pct,
    rows,
    SUBSTR(query, 1, 80) AS normalized_query
FROM pg_stat_statements
WHERE query NOT LIKE '%pg_stat_statements%'
ORDER BY total_exec_time DESC
LIMIT 5;

-- ============================================================================
-- 3. RESET METRICS FOR NEW BENCHMARK RUN
-- ============================================================================

-- Call this before running an isolated load test:
-- SELECT pg_stat_statements_reset();

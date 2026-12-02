-- ============================================================
-- P01 — 03_understand_source_grain.sql
-- Purpose:
-- Confirm the grain and natural/primary key of each staging table
-- before joins, aggregation and analytical modelling.
-- ============================================================


-- ============================================================
-- 01. Operational demand
-- Grain: one row per 5-minute dispatch interval
-- Key: dispatch_interval
--
-- Expected:
--   total_rows       = 105,120
--   unique_intervals = 105,120
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT dispatch_interval) AS unique_intervals
FROM staging.operational_demand;


-- ============================================================
-- 02. Market clearing price
-- Grain: one row per available 5-minute dispatch interval
-- Key: dispatch_interval
--
-- Expected:
--   total_rows       = 105,118
--   unique_intervals = 105,118
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT dispatch_interval) AS unique_intervals
FROM staging.market_clearing_price;


-- ============================================================
-- 03. Facility SCADA
-- Grain: one row per dispatch interval x facility
-- Key: (dispatch_interval, facility_code)
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT dispatch_interval) AS unique_intervals,
    COUNT(DISTINCT facility_code) AS unique_facilities
FROM staging.facility_scada;


-- Composite-key duplicate check
-- Expected: 0 rows

SELECT
    dispatch_interval,
    facility_code,
    COUNT(*) AS duplicate_count
FROM staging.facility_scada
GROUP BY
    dispatch_interval,
    facility_code
HAVING COUNT(*) > 1;


-- ============================================================
-- 04. Facility reference
-- Grain: one row per facility in the current reference snapshot
-- Key: facility_code
--
-- Expected:
--   total_rows        = 176
--   unique_facilities = 176
-- ============================================================

SELECT
    COUNT(*) AS total_rows,
    COUNT(DISTINCT facility_code) AS unique_facilities
FROM staging.facility_reference;

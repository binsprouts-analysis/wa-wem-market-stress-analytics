-- ============================================================
-- P01 — 07_create_market_interval_base.sql
-- Interval-level market analytics base
--
-- Purpose:
-- Create the reusable one-row-per-interval market/demand view
-- used by downstream SCADA and business analysis.
--
-- Grain:
--   one row = one 5-minute dispatch interval
--
-- Design:
-- - operational_demand is the canonical 105,120-interval timeline;
-- - market price is LEFT JOINed so two missing price records remain;
-- - price thresholds are calculated from the exact 2025 distribution;
-- - high_demand is a contextual flag based on the 2025 demand P90.
-- ============================================================


-- ============================================================
-- 01. Create analytics.market_interval_base
-- ============================================================

CREATE OR REPLACE VIEW analytics.market_interval_base AS

WITH price_thresholds AS (

    SELECT
        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p90,

        PERCENTILE_CONT(0.99)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p99

    FROM staging.market_clearing_price
),

demand_thresholds AS (

    SELECT
        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY operational_demand) AS p90

    FROM staging.operational_demand
)

SELECT
    d.dispatch_interval,

    d.operational_demand,
    d.unscheduled_operational_demand,
    d.operational_withdrawal,

    p.energy_clearing_price,
    p.failure_reason,

    CASE
        WHEN p.dispatch_interval IS NULL THEN FALSE
        ELSE TRUE
    END AS has_price_record,

    CASE
        WHEN p.dispatch_interval IS NULL THEN 'missing_price'
        WHEN p.energy_clearing_price >= pt.p99 THEN 'extreme'
        WHEN p.energy_clearing_price >= pt.p90 THEN 'high'
        ELSE 'normal'
    END AS price_stress_level,

    CASE
        WHEN d.operational_demand >= dt.p90 THEN TRUE
        ELSE FALSE
    END AS high_demand

FROM staging.operational_demand AS d

LEFT JOIN staging.market_clearing_price AS p
    ON d.dispatch_interval = p.dispatch_interval

CROSS JOIN price_thresholds AS pt
CROSS JOIN demand_thresholds AS dt;


-- ============================================================
-- 02. Validate row count, grain and missing-price preservation
--
-- Expected:
--   total_rows               = 105,120
--   unique_intervals         = 105,120
--   duplicate_interval_count = 0
--   missing_price_count      = 2
-- ============================================================

SELECT
    COUNT(*) AS total_rows,

    COUNT(DISTINCT dispatch_interval) AS unique_intervals,

    COUNT(*) - COUNT(DISTINCT dispatch_interval)
        AS duplicate_interval_count,

    COUNT(
        CASE
            WHEN has_price_record = FALSE THEN 1
        END
    ) AS missing_price_count

FROM analytics.market_interval_base;


-- ============================================================
-- 03. Validate preserved price-stress classification
--
-- Expected:
--   normal        = 94,603
--   high          =  9,460
--   extreme       =  1,055
--   missing_price =      2
-- ============================================================

SELECT
    price_stress_level,
    COUNT(*) AS interval_count
FROM analytics.market_interval_base
GROUP BY price_stress_level
ORDER BY price_stress_level;


-- ============================================================
-- Final validation and modelling decisions
-- ============================================================

-- analytics.market_interval_base is the canonical market/demand
-- interval view for P01.
--
-- Price-stress rules:
--   normal  : available price < 2025 P90
--   high    : 2025 P90 <= available price < 2025 P99
--   extreme : available price >= 2025 P99
--
-- Demand context:
--   high_demand = operational_demand >= 2025 P90
--
-- These are analytical rules derived from 2025 distributions,
-- not official WEM classifications.
--
-- A price row's existence is identified using p.dispatch_interval,
-- not failure_reason, because failure_reason can legitimately be
-- NULL for an existing price record.

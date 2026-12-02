-- ============================================================
-- P01 — 09_create_interval_analysis_base.sql
-- Final interval-level analytical dataset
--
-- Purpose:
-- Combine the validated market/demand view with validated SCADA
-- interval context into the canonical dataset used by business
-- analysis and Power BI.
--
-- Grain:
--   one row = one 5-minute dispatch interval
--
-- Dependency order:
--   07_create_market_interval_base.sql
--   08_explore_scada_interval_context.sql
--   09_create_interval_analysis_base.sql
-- ============================================================


-- ============================================================
-- 01. Create analytics.interval_analysis_base
-- ============================================================

CREATE OR REPLACE VIEW analytics.interval_analysis_base AS

SELECT
    m.dispatch_interval,

    m.operational_demand,
    m.unscheduled_operational_demand,
    m.operational_withdrawal,

    m.energy_clearing_price,
    m.failure_reason,
    m.has_price_record,
    m.price_stress_level,
    m.high_demand,

    s.facility_count,
    s.positive_facility_count,
    s.negative_facility_count,
    s.zero_facility_count,
    s.total_injection_mwh,
    s.total_withdrawal_mwh,
    s.net_scada_mwh,

    CASE
        WHEN s.dispatch_interval IS NULL THEN FALSE
        ELSE TRUE
    END AS has_scada_context

FROM analytics.market_interval_base AS m

LEFT JOIN analytics.scada_interval_context AS s
    ON m.dispatch_interval = s.dispatch_interval;


-- ============================================================
-- 02. Validate interval-analysis base structure
--
-- Expected:
--   total_rows               = 105,120
--   unique_intervals         = 105,120
--   duplicate_interval_count = 0
--   missing_scada_count      = 0
-- ============================================================

SELECT
    COUNT(*) AS total_rows,

    COUNT(DISTINCT dispatch_interval) AS unique_intervals,

    COUNT(*) - COUNT(DISTINCT dispatch_interval)
        AS duplicate_interval_count,

    COUNT(
        CASE
            WHEN has_scada_context = FALSE THEN 1
        END
    ) AS missing_scada_count

FROM analytics.interval_analysis_base;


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
FROM analytics.interval_analysis_base
GROUP BY price_stress_level
ORDER BY price_stress_level;


-- ============================================================
-- Final validation and modelling decisions
-- ============================================================

-- analytics.interval_analysis_base is the canonical interval-level
-- dataset for downstream P01 business analysis and Power BI.
--
-- It combines:
--   demand context;
--   market-price context and availability;
--   price_stress_level;
--   high_demand;
--   facility-count context;
--   injection / withdrawal / net SCADA measures;
--   SCADA availability.
--
-- Join design:
-- analytics.market_interval_base remains the canonical timeline.
-- analytics.scada_interval_context is LEFT JOINed on
-- dispatch_interval so market/demand coverage cannot be reduced.
--
-- Validation confirmed:
--   total intervals           : 105,120
--   unique dispatch intervals : 105,120
--   duplicate intervals       : 0
--   missing SCADA context     : 0
--
-- The price-stress classification remains unchanged after the join.

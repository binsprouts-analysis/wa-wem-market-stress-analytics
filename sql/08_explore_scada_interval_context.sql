-- ============================================================
-- P01 — 08_explore_scada_interval_context.sql
-- Interval-level SCADA context
--
-- Purpose:
-- Aggregate facility-level signed SCADA records to the same
-- one-row-per-5-minute grain as the market analytics base, validate
-- that aggregation, and compare SCADA context across price stress.
--
-- Input grain:
--   staging.facility_scada
--   one row = dispatch interval x facility
--
-- Output grain:
--   analytics.scada_interval_context
--   one row = one 5-minute dispatch interval
--
-- Sign handling:
--   positive average_mwh values contribute to injection;
--   negative average_mwh values contribute to withdrawal;
--   withdrawal remains negative so direction is preserved.
-- ============================================================


-- ============================================================
-- 01. Create analytics.scada_interval_context
-- ============================================================

CREATE OR REPLACE VIEW analytics.scada_interval_context AS

SELECT
    dispatch_interval,

    COUNT(DISTINCT facility_code) AS facility_count,

    COUNT(
        CASE
            WHEN average_mwh > 0 THEN 1
        END
    ) AS positive_facility_count,

    COUNT(
        CASE
            WHEN average_mwh < 0 THEN 1
        END
    ) AS negative_facility_count,

    COUNT(
        CASE
            WHEN average_mwh = 0 THEN 1
        END
    ) AS zero_facility_count,

    SUM(
        CASE
            WHEN average_mwh > 0 THEN average_mwh
            ELSE 0
        END
    ) AS total_injection_mwh,

    SUM(
        CASE
            WHEN average_mwh < 0 THEN average_mwh
            ELSE 0
        END
    ) AS total_withdrawal_mwh,

    SUM(average_mwh) AS net_scada_mwh

FROM staging.facility_scada

GROUP BY dispatch_interval;


-- ============================================================
-- 02. Validate interval-level SCADA aggregation
--
-- Expected:
--   total_intervals          = 105,120
--   facility_mismatch_count  = 0
--   net_mismatch_count       = 0
-- ============================================================

SELECT
    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN facility_count
                 <> positive_facility_count
                  + negative_facility_count
                  + zero_facility_count
            THEN 1
        END
    ) AS facility_mismatch_count,

    COUNT(
        CASE
            WHEN net_scada_mwh
                 <> total_injection_mwh + total_withdrawal_mwh
            THEN 1
        END
    ) AS net_mismatch_count

FROM analytics.scada_interval_context;


-- ============================================================
-- 03. Compare SCADA context across price-stress levels
--
-- Means and medians are both retained so that the interpretation
-- is not driven only by a small number of large observations.
-- ============================================================

SELECT
    m.price_stress_level,

    COUNT(*) AS interval_count,

    AVG(s.facility_count) AS avg_facility_count,

    AVG(s.total_injection_mwh) AS avg_injection_mwh,

    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY s.total_injection_mwh)
        AS median_injection_mwh,

    AVG(s.total_withdrawal_mwh) AS avg_withdrawal_mwh,

    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY s.total_withdrawal_mwh)
        AS median_withdrawal_mwh,

    AVG(s.net_scada_mwh) AS avg_net_scada_mwh,

    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY s.net_scada_mwh)
        AS median_net_scada_mwh

FROM analytics.market_interval_base AS m

LEFT JOIN analytics.scada_interval_context AS s
    ON m.dispatch_interval = s.dispatch_interval

GROUP BY m.price_stress_level

ORDER BY m.price_stress_level;


-- ============================================================
-- Final findings and modelling decisions
-- ============================================================

-- Validated coverage:
--   aggregated intervals      : 105,120
--   facility-count mismatches : 0
--   net-SCADA mismatches      : 0
--
-- Validation identities:
--   facility_count
--     = positive_facility_count
--     + negative_facility_count
--     + zero_facility_count
--
--   net_scada_mwh
--     = total_injection_mwh
--     + total_withdrawal_mwh
--
-- Stress-context results:
--
-- Normal:
--   avg injection      ~ 169.44 MWh
--   median injection   ~ 166.96 MWh
--   avg withdrawal     ~  -7.62 MWh
--   median withdrawal  ~  -3.03 MWh
--   avg net SCADA      ~ 161.82 MWh
--   median net SCADA   ~ 160.64 MWh
--
-- High:
--   avg injection      ~ 226.47 MWh
--   median injection   ~ 223.65 MWh
--   avg withdrawal     ~  -3.63 MWh
--   median withdrawal  ~  -0.86 MWh
--   avg net SCADA      ~ 222.84 MWh
--   median net SCADA   ~ 220.64 MWh
--
-- Extreme:
--   avg injection      ~ 241.84 MWh
--   median injection   ~ 237.75 MWh
--   avg withdrawal     ~  -4.44 MWh
--   median withdrawal  ~  -0.75 MWh
--   avg net SCADA      ~ 237.39 MWh
--   median net SCADA   ~ 232.72 MWh
--
-- Average facility counts are similar across normal/high/extreme
-- contexts (~73), so the higher aggregate injection in high/extreme
-- contexts is not explained simply by more facilities being present.
--
-- Interpretation:
-- High/extreme price intervals are associated with higher aggregate
-- injection and higher net SCADA. This is association, not evidence
-- that injection causes price stress.
--
-- These aggregate SCADA measures describe the facilities contained
-- in the SCADA source and should not be labelled as complete WA
-- generation totals.

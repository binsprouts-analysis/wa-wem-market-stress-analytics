-- ============================================================
-- P01 — 06_explore_operational_demand.sql
-- Operational demand exploratory analysis
--
-- Purpose:
-- Profile the 2025 Operational Demand distribution, test its
-- relationship with price-stress contexts, and freeze a high-demand
-- contextual flag for the MVP.
--
-- Source grain:
--   one row = one 5-minute dispatch interval
--
-- Important:
-- high_demand is a contextual analytical flag, not an official
-- WEM threshold and not a substitute for price_stress_level.
-- ============================================================


-- ============================================================
-- 01. Operational demand distribution and percentile thresholds
-- ============================================================

SELECT
    MIN(operational_demand) AS min_demand,

    PERCENTILE_CONT(0.25)
        WITHIN GROUP (ORDER BY operational_demand) AS p25,

    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY operational_demand) AS median_demand,

    PERCENTILE_CONT(0.75)
        WITHIN GROUP (ORDER BY operational_demand) AS p75,

    PERCENTILE_CONT(0.90)
        WITHIN GROUP (ORDER BY operational_demand) AS p90,

    PERCENTILE_CONT(0.95)
        WITHIN GROUP (ORDER BY operational_demand) AS p95,

    PERCENTILE_CONT(0.99)
        WITHIN GROUP (ORDER BY operational_demand) AS p99,

    MAX(operational_demand) AS max_demand

FROM staging.operational_demand;


-- ============================================================
-- 02. Compare demand across market price stress levels
--
-- Demand is the preserved 105,120-interval timeline. Market price
-- is LEFT JOINed so the two missing price intervals remain visible.
-- ============================================================

WITH thresholds AS (

    SELECT
        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p90,

        PERCENTILE_CONT(0.99)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p99

    FROM staging.market_clearing_price
)

SELECT
    CASE
        WHEN p.energy_clearing_price >= t.p99 THEN 'extreme'
        WHEN p.energy_clearing_price >= t.p90 THEN 'high'
        WHEN p.energy_clearing_price IS NULL THEN 'missing_price'
        ELSE 'normal'
    END AS stress_level,

    COUNT(*) AS interval_count,

    AVG(d.operational_demand) AS avg_demand,

    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY d.operational_demand) AS median_demand

FROM staging.operational_demand AS d

LEFT JOIN staging.market_clearing_price AS p
    ON d.dispatch_interval = p.dispatch_interval

CROSS JOIN thresholds AS t

GROUP BY
    CASE
        WHEN p.energy_clearing_price >= t.p99 THEN 'extreme'
        WHEN p.energy_clearing_price >= t.p90 THEN 'high'
        WHEN p.energy_clearing_price IS NULL THEN 'missing_price'
        ELSE 'normal'
    END

ORDER BY stress_level;


-- ============================================================
-- 03. Measure overlap between price stress and high demand
--
-- Exploratory high-demand rule:
--   operational_demand >= 2025 P90
-- ============================================================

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
    CASE
        WHEN p.energy_clearing_price >= pt.p99 THEN 'extreme'
        WHEN p.energy_clearing_price >= pt.p90 THEN 'high'
        WHEN p.energy_clearing_price IS NULL THEN 'missing_price'
        ELSE 'normal'
    END AS stress_level,

    COUNT(*) AS interval_count,

    COUNT(
        CASE
            WHEN d.operational_demand >= dt.p90 THEN 1
        END
    ) AS high_demand_count,

    100.0 * COUNT(
        CASE
            WHEN d.operational_demand >= dt.p90 THEN 1
        END
    ) / COUNT(*) AS high_demand_pct

FROM staging.operational_demand AS d

LEFT JOIN staging.market_clearing_price AS p
    ON d.dispatch_interval = p.dispatch_interval

CROSS JOIN price_thresholds AS pt
CROSS JOIN demand_thresholds AS dt

GROUP BY
    CASE
        WHEN p.energy_clearing_price >= pt.p99 THEN 'extreme'
        WHEN p.energy_clearing_price >= pt.p90 THEN 'high'
        WHEN p.energy_clearing_price IS NULL THEN 'missing_price'
        ELSE 'normal'
    END

ORDER BY stress_level;


-- ============================================================
-- 04. Validate high-demand classification
--
-- Expected:
--   high_demand   = 10,512 intervals (10.0%)
--   normal_demand = 94,608 intervals (90.0%)
-- ============================================================

WITH demand_thresholds AS (

    SELECT
        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY operational_demand) AS p90

    FROM staging.operational_demand
)

SELECT
    CASE
        WHEN d.operational_demand >= t.p90 THEN 'high_demand'
        ELSE 'normal_demand'
    END AS demand_level,

    COUNT(*) AS interval_count,

    100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER () AS interval_pct

FROM staging.operational_demand AS d
CROSS JOIN demand_thresholds AS t

GROUP BY
    CASE
        WHEN d.operational_demand >= t.p90 THEN 'high_demand'
        ELSE 'normal_demand'
    END

ORDER BY demand_level;


-- ============================================================
-- Final findings and MVP decisions
-- ============================================================

-- 2025 Operational Demand distribution:
--   Min    :  662.03 MW
--   P25    : 1795.57 MW
--   Median : 2051.80 MW
--   P75    : 2401.77 MW
--   P90    : 2800.77 MW
--   P95    : 3056.81 MW
--   P99    : 3636.18 MW
--   Max    : 4481.82 MW
--
-- Demand by price-stress context:
--   normal  : avg ~2033.78 MW; median ~2004.26 MW
--   high    : avg ~2721.08 MW; median ~2687.48 MW
--   extreme : avg ~2906.31 MW; median ~2854.93 MW
--
-- High-demand overlap:
--   normal-price intervals  :  6.33% high demand
--   high-price intervals    : 41.90% high demand
--   extreme-price intervals : 53.36% high demand
--
-- Frozen MVP contextual flag:
--   high_demand = operational_demand >= 2025 P90
--
-- Validation:
--   high_demand   : 10,512 intervals = 10.0%
--   normal_demand : 94,608 intervals = 90.0%
--
-- Interpretation:
-- Operational Demand is substantially higher during high/extreme
-- price contexts, but this is an association rather than evidence
-- that high demand causes high prices.
--
-- high_demand supports contextual comparison and does not replace
-- the price-based stress classification. The P90 threshold is an
-- analytical 2025 rule, not an official WEM threshold.

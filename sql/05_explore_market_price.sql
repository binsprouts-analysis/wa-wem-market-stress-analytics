-- ============================================================
-- P01 — 05_explore_market_price.sql
-- Market-price exploratory analysis
--
-- Purpose:
-- Profile the 2025 Energy Clearing Price distribution and freeze
-- reproducible analytical rules for price-stress classification
-- and negative-price treatment.
--
-- Source grain:
--   one row = one available 5-minute dispatch interval
--
-- Important:
-- Percentile thresholds are analytical definitions derived from
-- the 2025 distribution. They are not official WEM classifications.
-- ============================================================


-- ============================================================
-- 01. Market price distribution and percentile thresholds
-- ============================================================

SELECT
    MIN(energy_clearing_price) AS min_price,

    PERCENTILE_CONT(0.25)
        WITHIN GROUP (ORDER BY energy_clearing_price) AS p25,

    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY energy_clearing_price) AS median_price,

    PERCENTILE_CONT(0.75)
        WITHIN GROUP (ORDER BY energy_clearing_price) AS p75,

    PERCENTILE_CONT(0.90)
        WITHIN GROUP (ORDER BY energy_clearing_price) AS p90,

    PERCENTILE_CONT(0.95)
        WITHIN GROUP (ORDER BY energy_clearing_price) AS p95,

    PERCENTILE_CONT(0.99)
        WITHIN GROUP (ORDER BY energy_clearing_price) AS p99,

    MAX(energy_clearing_price) AS max_price

FROM staging.market_clearing_price;


-- ============================================================
-- 02. Compare candidate percentile thresholds using exact values
--
-- Thresholds are calculated and reused in the same statement so
-- rounded display values are not hard-coded into the analysis.
-- ============================================================

WITH thresholds AS (

    SELECT
        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p90,

        PERCENTILE_CONT(0.95)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p95,

        PERCENTILE_CONT(0.99)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p99

    FROM staging.market_clearing_price
)

SELECT
    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p90 THEN 1
        END
    ) AS at_or_above_p90,

    100.0 * COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p90 THEN 1
        END
    ) / COUNT(*) AS at_or_above_p90_pct,

    COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p95 THEN 1
        END
    ) AS at_or_above_p95,

    100.0 * COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p95 THEN 1
        END
    ) / COUNT(*) AS at_or_above_p95_pct,

    COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p99 THEN 1
        END
    ) AS at_or_above_p99,

    100.0 * COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p99 THEN 1
        END
    ) / COUNT(*) AS at_or_above_p99_pct

FROM staging.market_clearing_price AS p
CROSS JOIN thresholds AS t;


-- ============================================================
-- 03. Check observations at percentile boundaries
--
-- This explains why a >= percentile threshold can include more
-- than the nominal tail share when many observations tie at the
-- boundary value.
-- ============================================================

WITH thresholds AS (

    SELECT
        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p90,

        PERCENTILE_CONT(0.95)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p95,

        PERCENTILE_CONT(0.99)
            WITHIN GROUP (ORDER BY energy_clearing_price) AS p99

    FROM staging.market_clearing_price
)

SELECT
    'P90' AS threshold,
    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN p.energy_clearing_price > t.p90 THEN 1
        END
    ) AS above,

    COUNT(
        CASE
            WHEN p.energy_clearing_price = t.p90 THEN 1
        END
    ) AS equal,

    COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p90 THEN 1
        END
    ) AS at_or_above

FROM staging.market_clearing_price AS p
CROSS JOIN thresholds AS t

UNION ALL

SELECT
    'P95' AS threshold,
    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN p.energy_clearing_price > t.p95 THEN 1
        END
    ) AS above,

    COUNT(
        CASE
            WHEN p.energy_clearing_price = t.p95 THEN 1
        END
    ) AS equal,

    COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p95 THEN 1
        END
    ) AS at_or_above

FROM staging.market_clearing_price AS p
CROSS JOIN thresholds AS t

UNION ALL

SELECT
    'P99' AS threshold,
    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN p.energy_clearing_price > t.p99 THEN 1
        END
    ) AS above,

    COUNT(
        CASE
            WHEN p.energy_clearing_price = t.p99 THEN 1
        END
    ) AS equal,

    COUNT(
        CASE
            WHEN p.energy_clearing_price >= t.p99 THEN 1
        END
    ) AS at_or_above

FROM staging.market_clearing_price AS p
CROSS JOIN thresholds AS t;


-- ============================================================
-- 04. Classify intervals by market price stress level
--
-- MVP rule:
--   normal  : price < P90
--   high    : P90 <= price < P99
--   extreme : price >= P99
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
        ELSE 'normal'
    END AS stress_level,

    COUNT(*) AS interval_count,

    100.0 * COUNT(*)
        / SUM(COUNT(*)) OVER () AS interval_pct

FROM staging.market_clearing_price AS p
CROSS JOIN thresholds AS t

GROUP BY
    CASE
        WHEN p.energy_clearing_price >= t.p99 THEN 'extreme'
        WHEN p.energy_clearing_price >= t.p90 THEN 'high'
        ELSE 'normal'
    END

ORDER BY interval_count DESC;


-- ============================================================
-- 05. Explore negative-price intervals
--
-- Negative prices are retained as a separate market condition;
-- they are not forced into a generic low-stress category.
-- ============================================================

SELECT
    COUNT(
        CASE
            WHEN energy_clearing_price < 0 THEN 1
        END
    ) AS negative_interval_count,

    100.0 * COUNT(
        CASE
            WHEN energy_clearing_price < 0 THEN 1
        END
    ) / COUNT(*) AS negative_interval_pct,

    MIN(
        CASE
            WHEN energy_clearing_price < 0 THEN energy_clearing_price
        END
    ) AS min_negative_price,

    AVG(
        CASE
            WHEN energy_clearing_price < 0 THEN energy_clearing_price
        END
    ) AS avg_negative_price

FROM staging.market_clearing_price;


-- ============================================================
-- Final findings and MVP decisions
-- ============================================================

-- 2025 Energy Clearing Price distribution:
--   Min    : -208.20
--   P25    :   68.14
--   Median :   88.24
--   P75    :  106.40
--   P90    :  136.05
--   P95    :  154.34
--   P99    :  254.32
--   Max    : 1100.00
--
-- P95 boundary tie:
--   price > P95  : 4,816 intervals
--   price = P95  :   760 intervals
--   price >= P95 : 5,576 intervals
--
-- Frozen MVP price-stress classification:
--   normal  : price < P90
--   high    : P90 <= price < P99
--   extreme : price >= P99
--
-- Observed available-price counts:
--   normal  : 94,603 intervals (~90.0%)
--   high    :  9,460 intervals (~9.0%)
--   extreme :  1,055 intervals (~1.0%)
--
-- Negative-price intervals:
--   count            : 5,763
--   share            : ~5.48%
--   minimum price    : -208.20
--   average negative : ~-19.03
--
-- These thresholds are relative to the 2025 distribution and
-- should not be described as official or timeless WEM rules.

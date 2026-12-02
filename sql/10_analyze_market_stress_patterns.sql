-- ============================================================
-- P01 — 10_analyze_market_stress_patterns.sql
-- Market stress pattern analysis
--
-- Purpose:
-- Identify when high-price and extreme-price conditions occur
-- and examine the demand and operational context associated
-- with those periods.
--
-- Primary source:
--   analytics.interval_analysis_base
--
-- Trading-day convention:
--   WEM trading day starts at 08:00 AWST. Monthly/day/hour groupings
--   therefore use dispatch_interval - INTERVAL '8 hours'.
--
-- Daily percentage convention:
--   all 288 trading-day intervals remain in the denominator.
--   The two intervals with missing price records are preserved and
--   are not classified as high/extreme stress.
-- ============================================================


-- ============================================================
-- 01. Measure monthly price-stress frequency
-- ============================================================
SELECT
    DATE_TRUNC(
        'month',
        dispatch_interval - INTERVAL '8 hours'
    ) AS trading_month,

    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN price_stress_level = 'high' THEN 1
        END
    ) AS high_count,

    COUNT(
        CASE
            WHEN price_stress_level = 'extreme' THEN 1
        END
    ) AS extreme_count,

    COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) AS stress_count,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) / COUNT(*) AS stress_pct

FROM analytics.interval_analysis_base

GROUP BY
    DATE_TRUNC(
        'month',
        dispatch_interval - INTERVAL '8 hours'
    )

ORDER BY trading_month;


-- ============================================================
-- 02. Separate monthly high-price and extreme-price rates
-- ============================================================
SELECT
    DATE_TRUNC(
        'month',
        dispatch_interval - INTERVAL '8 hours'
    ) AS trading_month,

    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN price_stress_level = 'high' THEN 1
        END
    ) AS high_count,

    COUNT(
        CASE
            WHEN price_stress_level = 'extreme' THEN 1
        END
    ) AS extreme_count,

    COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) AS stress_count,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level = 'high' THEN 1
        END
    ) / COUNT(*) AS high_pct,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level = 'extreme' THEN 1
        END
    ) / COUNT(*) AS extreme_pct

FROM analytics.interval_analysis_base

GROUP BY
    DATE_TRUNC(
        'month',
        dispatch_interval - INTERVAL '8 hours'
    )

ORDER BY trading_month;


-- ============================================================
-- 03. Identify trading days with highest stress concentration
-- ============================================================
SELECT
    DATE_TRUNC(
        'day',
        dispatch_interval - INTERVAL '8 hours'
    ) AS trading_day,

    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN price_stress_level = 'high' THEN 1
        END
    ) AS high_count,

    COUNT(
        CASE
            WHEN price_stress_level = 'extreme' THEN 1
        END
    ) AS extreme_count,

    COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) AS stress_count,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) / COUNT(*) AS stress_pct

FROM analytics.interval_analysis_base

GROUP BY
    DATE_TRUNC(
        'day',
        dispatch_interval - INTERVAL '8 hours'
    )

ORDER BY stress_pct DESC
LIMIT 10;


-- ============================================================
-- 04. Profile operational conditions on high-stress trading days
-- ============================================================
SELECT
    DATE_TRUNC(
        'day',
        dispatch_interval - INTERVAL '8 hours'
    ) AS trading_day,

    COUNT(*) AS total_intervals,

    COUNT(
        CASE
            WHEN price_stress_level = 'high' THEN 1
        END
    ) AS high_count,

    COUNT(
        CASE
            WHEN price_stress_level = 'extreme' THEN 1
        END
    ) AS extreme_count,

    COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) AS stress_count,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) / COUNT(*) AS stress_pct,

    AVG(energy_clearing_price) AS avg_energy_price,

    MAX(energy_clearing_price) AS max_energy_price,

    AVG(operational_demand) AS avg_operational_demand,

    100.0 * COUNT(
        CASE
            WHEN high_demand THEN 1
        END
    ) / COUNT(*) AS high_demand_pct,
    
    AVG(total_injection_mwh) AS avg_injection_mwh,

    AVG(net_scada_mwh) AS avg_net_scada_mwh

FROM analytics.interval_analysis_base

GROUP BY
    DATE_TRUNC(
        'day',
        dispatch_interval - INTERVAL '8 hours'
    )

ORDER BY stress_pct DESC
LIMIT 10;


-- ============================================================
-- 05. Examine intraday stress patterns on key trading days
-- ============================================================
WITH key_days AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        ) AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base

    WHERE DATE_TRUNC(
        'day',
        dispatch_interval - INTERVAL '8 hours'
    )::date IN (
        '2025-08-25',
        '2025-08-26',
        '2025-08-27',
        '2025-01-20',
        '2025-04-22'
    )
)

SELECT
    trading_day,
    trading_hour,

    COUNT(*) AS interval_count,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) / COUNT(*) AS stress_pct,

    AVG(energy_clearing_price) AS avg_energy_price,

    MAX(energy_clearing_price) AS max_energy_price,

    AVG(operational_demand) AS avg_operational_demand,

    100.0 * COUNT(
        CASE
            WHEN high_demand THEN 1
        END
    ) / COUNT(*) AS high_demand_pct

FROM key_days

GROUP BY
    trading_day,
    trading_hour

ORDER BY
    trading_day,
    trading_hour;


-- ============================================================
-- 06. Profile hourly conditions on the highest-stress trading day
-- ============================================================
WITH key_days AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        ) AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base

    WHERE DATE_TRUNC(
        'day',
        dispatch_interval - INTERVAL '8 hours'
    )::date = '2025-08-27'
)

SELECT
    trading_hour,

    MIN(dispatch_interval) AS hour_start,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level IN ('high', 'extreme') THEN 1
        END
    ) / COUNT(*) AS stress_pct,

    100.0 * COUNT(
        CASE
            WHEN price_stress_level = 'extreme' THEN 1
        END
    ) / COUNT(*) AS extreme_pct,

    AVG(energy_clearing_price) AS avg_energy_price,

    MAX(energy_clearing_price) AS max_energy_price,

    AVG(operational_demand) AS avg_operational_demand,

    100.0 * COUNT(
        CASE
            WHEN high_demand THEN 1
        END
    ) / COUNT(*) AS high_demand_pct,

    AVG(total_injection_mwh) AS avg_injection_mwh,

    AVG(net_scada_mwh) AS avg_net_scada_mwh

FROM key_days

GROUP BY
    trading_hour

ORDER BY
    trading_hour;


-- ============================================================
-- 07. Summarise intraday stress characteristics by trading day
-- ============================================================
WITH hourly_profile AS (

    SELECT
        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        ) AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct,

        100.0 * COUNT(
            CASE
                WHEN high_demand THEN 1
            END
        ) / COUNT(*) AS high_demand_pct

    FROM analytics.interval_analysis_base

    WHERE DATE_TRUNC(
        'day',
        dispatch_interval - INTERVAL '8 hours'
    )::date IN (
        '2025-08-25',
        '2025-08-26',
        '2025-08-27',
        '2025-01-20',
        '2025-04-22'
    )

    GROUP BY
        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        ),
        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        )
)

SELECT
    trading_day,

    COUNT(*) AS total_hours,

    COUNT(
        CASE
            WHEN stress_pct = 100 THEN 1
        END
    ) AS hours_100pct_stress,

    COUNT(
        CASE
            WHEN extreme_pct >= 50 THEN 1
        END
    ) AS hours_50pct_plus_extreme,

    AVG(stress_pct) AS avg_hourly_stress_pct,

    AVG(extreme_pct) AS avg_hourly_extreme_pct,

    AVG(high_demand_pct) AS avg_hourly_high_demand_pct

FROM hourly_profile

GROUP BY trading_day

ORDER BY trading_day;


-- ============================================================
-- 08. Build daily stress profile metrics for all trading days
-- ============================================================
WITH interval_labeled AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        )::date AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base
),

daily_profile AS (

    SELECT
        trading_day,

        COUNT(*) AS total_intervals,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct,

        100.0 * COUNT(
            CASE
                WHEN high_demand THEN 1
            END
        ) / COUNT(*) AS high_demand_pct,

        AVG(energy_clearing_price) AS avg_energy_price,

        MAX(energy_clearing_price) AS max_energy_price,

        AVG(operational_demand) AS avg_operational_demand,

        AVG(total_injection_mwh) AS avg_injection_mwh,

        AVG(net_scada_mwh) AS avg_net_scada_mwh

    FROM interval_labeled

    GROUP BY trading_day
),

hourly_profile AS (

    SELECT
        trading_day,
        trading_hour,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct

    FROM interval_labeled

    GROUP BY
        trading_day,
        trading_hour
),

hourly_summary AS (

    SELECT
        trading_day,

        COUNT(*) AS total_hours,

        COUNT(
            CASE
                WHEN stress_pct = 100 THEN 1
            END
        ) AS hours_100pct_stress,

        COUNT(
            CASE
                WHEN extreme_pct >= 50 THEN 1
            END
        ) AS hours_50pct_plus_extreme

    FROM hourly_profile

    GROUP BY trading_day
)

SELECT
    d.*,

    h.total_hours,
    h.hours_100pct_stress,
    h.hours_50pct_plus_extreme

FROM daily_profile AS d

LEFT JOIN hourly_summary AS h
    ON d.trading_day = h.trading_day

ORDER BY d.trading_day;


-- ============================================================
-- 09. Profile daily stress metric distributions
-- ============================================================
WITH interval_labeled AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        )::date AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base
),

daily_profile AS (

    SELECT
        trading_day,

        COUNT(*) AS total_intervals,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct,

        100.0 * COUNT(
            CASE
                WHEN high_demand THEN 1
            END
        ) / COUNT(*) AS high_demand_pct,

        AVG(energy_clearing_price) AS avg_energy_price,

        MAX(energy_clearing_price) AS max_energy_price,

        AVG(operational_demand) AS avg_operational_demand,

        AVG(total_injection_mwh) AS avg_injection_mwh,

        AVG(net_scada_mwh) AS avg_net_scada_mwh

    FROM interval_labeled

    GROUP BY trading_day
),

hourly_profile AS (

    SELECT
        trading_day,
        trading_hour,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct

    FROM interval_labeled

    GROUP BY
        trading_day,
        trading_hour
),

hourly_summary AS (

    SELECT
        trading_day,

        COUNT(*) AS total_hours,

        COUNT(
            CASE
                WHEN stress_pct = 100 THEN 1
            END
        ) AS hours_100pct_stress,

        COUNT(
            CASE
                WHEN extreme_pct >= 50 THEN 1
            END
        ) AS hours_50pct_plus_extreme

    FROM hourly_profile

    GROUP BY trading_day
),

daily_metrics AS (

    SELECT
        d.trading_day,
        d.stress_pct,
        d.extreme_pct,
        d.high_demand_pct,
        h.hours_100pct_stress,
        h.hours_50pct_plus_extreme

    FROM daily_profile AS d

    LEFT JOIN hourly_summary AS h
        ON d.trading_day = h.trading_day
)

SELECT
    -- stress_pct distribution
    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY stress_pct) AS stress_p50,

    PERCENTILE_CONT(0.75)
        WITHIN GROUP (ORDER BY stress_pct) AS stress_p75,

    PERCENTILE_CONT(0.90)
        WITHIN GROUP (ORDER BY stress_pct) AS stress_p90,

    PERCENTILE_CONT(0.95)
        WITHIN GROUP (ORDER BY stress_pct) AS stress_p95,

    -- extreme_pct distribution
    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY extreme_pct) AS extreme_p50,

    PERCENTILE_CONT(0.75)
        WITHIN GROUP (ORDER BY extreme_pct) AS extreme_p75,

    PERCENTILE_CONT(0.90)
        WITHIN GROUP (ORDER BY extreme_pct) AS extreme_p90,

    PERCENTILE_CONT(0.95)
        WITHIN GROUP (ORDER BY extreme_pct) AS extreme_p95,

    -- high_demand_pct distribution
    PERCENTILE_CONT(0.50)
        WITHIN GROUP (ORDER BY high_demand_pct) AS demand_p50,

    PERCENTILE_CONT(0.75)
        WITHIN GROUP (ORDER BY high_demand_pct) AS demand_p75,

    PERCENTILE_CONT(0.90)
        WITHIN GROUP (ORDER BY high_demand_pct) AS demand_p90,

    PERCENTILE_CONT(0.95)
        WITHIN GROUP (ORDER BY high_demand_pct) AS demand_p95

FROM daily_metrics;


-- ============================================================
-- 10. Profile hourly persistence metric distributions
-- ============================================================
WITH interval_labeled AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        )::date AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base
),

daily_profile AS (

    SELECT
        trading_day,

        COUNT(*) AS total_intervals,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct,

        100.0 * COUNT(
            CASE
                WHEN high_demand THEN 1
            END
        ) / COUNT(*) AS high_demand_pct,

        AVG(energy_clearing_price) AS avg_energy_price,

        MAX(energy_clearing_price) AS max_energy_price,

        AVG(operational_demand) AS avg_operational_demand,

        AVG(total_injection_mwh) AS avg_injection_mwh,

        AVG(net_scada_mwh) AS avg_net_scada_mwh

    FROM interval_labeled

    GROUP BY trading_day
),

hourly_profile AS (

    SELECT
        trading_day,
        trading_hour,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct

    FROM interval_labeled

    GROUP BY
        trading_day,
        trading_hour
),

hourly_summary AS (

    SELECT
        trading_day,

        COUNT(*) AS total_hours,

        COUNT(
            CASE
                WHEN stress_pct = 100 THEN 1
            END
        ) AS hours_100pct_stress,

        COUNT(
            CASE
                WHEN extreme_pct >= 50 THEN 1
            END
        ) AS hours_50pct_plus_extreme

    FROM hourly_profile

    GROUP BY trading_day
),

daily_metrics AS (

    SELECT
        d.trading_day,
        d.stress_pct,
        d.extreme_pct,
        d.high_demand_pct,
        h.hours_100pct_stress,
        h.hours_50pct_plus_extreme

    FROM daily_profile AS d

    LEFT JOIN hourly_summary AS h
        ON d.trading_day = h.trading_day
)

SELECT
    PERCENTILE_DISC(0.50)
    WITHIN GROUP (ORDER BY hours_100pct_stress) AS stress_hours_p50,

    PERCENTILE_DISC(0.75)
    WITHIN GROUP (ORDER BY hours_100pct_stress) AS stress_hours_p75,

    PERCENTILE_DISC(0.90)
    WITHIN GROUP (ORDER BY hours_100pct_stress) AS stress_hours_p90,

    PERCENTILE_DISC(0.95)
    WITHIN GROUP (ORDER BY hours_100pct_stress) AS stress_hours_p95,

    MAX(hours_100pct_stress) AS max_stress_hours,

    PERCENTILE_DISC(0.50)
    WITHIN GROUP (ORDER BY hours_50pct_plus_extreme) AS extreme_hours_p50,

    PERCENTILE_DISC(0.75)
    WITHIN GROUP (ORDER BY hours_50pct_plus_extreme) AS extreme_hours_p75,

    PERCENTILE_DISC(0.90)
    WITHIN GROUP (ORDER BY hours_50pct_plus_extreme) AS extreme_hours_p90,

    PERCENTILE_DISC(0.95)
    WITHIN GROUP (ORDER BY hours_50pct_plus_extreme) AS extreme_hours_p95,

    MAX(hours_50pct_plus_extreme) AS max_extreme_hours

FROM daily_metrics;


-- ============================================================
-- 11. Test candidate event-profile thresholds
-- ============================================================
WITH interval_labeled AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        )::date AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base
),

daily_profile AS (

    SELECT
        trading_day,

        COUNT(*) AS total_intervals,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct,

        100.0 * COUNT(
            CASE
                WHEN high_demand THEN 1
            END
        ) / COUNT(*) AS high_demand_pct,

        AVG(energy_clearing_price) AS avg_energy_price,

        MAX(energy_clearing_price) AS max_energy_price,

        AVG(operational_demand) AS avg_operational_demand,

        AVG(total_injection_mwh) AS avg_injection_mwh,

        AVG(net_scada_mwh) AS avg_net_scada_mwh

    FROM interval_labeled

    GROUP BY trading_day
),

hourly_profile AS (

    SELECT
        trading_day,
        trading_hour,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct

    FROM interval_labeled

    GROUP BY
        trading_day,
        trading_hour
),

hourly_summary AS (

    SELECT
        trading_day,

        COUNT(*) AS total_hours,

        COUNT(
            CASE
                WHEN stress_pct = 100 THEN 1
            END
        ) AS hours_100pct_stress,

        COUNT(
            CASE
                WHEN extreme_pct >= 50 THEN 1
            END
        ) AS hours_50pct_plus_extreme

    FROM hourly_profile

    GROUP BY trading_day
),

daily_metrics AS (

    SELECT
        d.trading_day,
        d.stress_pct,
        d.extreme_pct,
        d.high_demand_pct,
        h.hours_100pct_stress,
        h.hours_50pct_plus_extreme

    FROM daily_profile AS d

    LEFT JOIN hourly_summary AS h
        ON d.trading_day = h.trading_day
),

profile_thresholds AS (

    SELECT
        PERCENTILE_DISC(0.95)
            WITHIN GROUP (ORDER BY hours_100pct_stress)
            AS persistent_hours_threshold,

        PERCENTILE_DISC(0.95)
            WITHIN GROUP (ORDER BY hours_50pct_plus_extreme)
            AS extreme_hours_threshold,

        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY high_demand_pct)
            AS demand_heavy_threshold

    FROM daily_metrics
)

SELECT
    COUNT(
        CASE
            WHEN d.hours_100pct_stress >= t.persistent_hours_threshold THEN 1
        END
    ) AS persistent_day_count,

    COUNT(
        CASE
            WHEN d.hours_50pct_plus_extreme >= t.extreme_hours_threshold THEN 1
        END
    ) AS extreme_heavy_day_count,

    COUNT(
        CASE
            WHEN d.high_demand_pct >= t.demand_heavy_threshold THEN 1
        END
    ) AS demand_heavy_day_count

FROM daily_metrics AS d
CROSS JOIN profile_thresholds AS t;


-- ============================================================
-- 12. Measure overlap between candidate event-profile flags
-- ============================================================
WITH interval_labeled AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        )::date AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base
),

daily_profile AS (

    SELECT
        trading_day,

        COUNT(*) AS total_intervals,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct,

        100.0 * COUNT(
            CASE
                WHEN high_demand THEN 1
            END
        ) / COUNT(*) AS high_demand_pct,

        AVG(energy_clearing_price) AS avg_energy_price,

        MAX(energy_clearing_price) AS max_energy_price,

        AVG(operational_demand) AS avg_operational_demand,

        AVG(total_injection_mwh) AS avg_injection_mwh,

        AVG(net_scada_mwh) AS avg_net_scada_mwh

    FROM interval_labeled

    GROUP BY trading_day
),

hourly_profile AS (

    SELECT
        trading_day,
        trading_hour,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct

    FROM interval_labeled

    GROUP BY
        trading_day,
        trading_hour
),

hourly_summary AS (

    SELECT
        trading_day,

        COUNT(*) AS total_hours,

        COUNT(
            CASE
                WHEN stress_pct = 100 THEN 1
            END
        ) AS hours_100pct_stress,

        COUNT(
            CASE
                WHEN extreme_pct >= 50 THEN 1
            END
        ) AS hours_50pct_plus_extreme

    FROM hourly_profile

    GROUP BY trading_day
),

daily_metrics AS (

    SELECT
        d.trading_day,
        d.stress_pct,
        d.extreme_pct,
        d.high_demand_pct,
        h.hours_100pct_stress,
        h.hours_50pct_plus_extreme

    FROM daily_profile AS d

    LEFT JOIN hourly_summary AS h
        ON d.trading_day = h.trading_day
),

profile_thresholds AS (

    SELECT
        PERCENTILE_DISC(0.95)
            WITHIN GROUP (ORDER BY hours_100pct_stress)
            AS persistent_hours_threshold,

        PERCENTILE_DISC(0.95)
            WITHIN GROUP (ORDER BY hours_50pct_plus_extreme)
            AS extreme_hours_threshold,

        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY high_demand_pct)
            AS demand_heavy_threshold

    FROM daily_metrics
)

SELECT
    COUNT(
        CASE
            WHEN d.hours_100pct_stress >= t.persistent_hours_threshold
            AND d.hours_50pct_plus_extreme >= t.extreme_hours_threshold
            THEN 1
        END
    ) AS persistent_and_extreme_count,

    COUNT(
        CASE
            WHEN d.hours_100pct_stress >= t.persistent_hours_threshold
            AND d.high_demand_pct >= t.demand_heavy_threshold
            THEN 1
        END
    ) AS persistent_and_demand_count,

    COUNT(
        CASE
            WHEN d.hours_50pct_plus_extreme >= t.extreme_hours_threshold
            AND d.high_demand_pct >= t.demand_heavy_threshold
            THEN 1
        END
    ) AS extreme_and_demand_count,

    COUNT(
        CASE
            WHEN d.hours_100pct_stress >= t.persistent_hours_threshold
            AND d.hours_50pct_plus_extreme >= t.extreme_hours_threshold
            AND d.high_demand_pct >= t.demand_heavy_threshold
            THEN 1
        END
    ) AS persistent_and_extreme_and_demand_count

FROM daily_metrics AS d
CROSS JOIN profile_thresholds AS t;


-- ============================================================
-- 13. Create analytics.daily_stress_profile view
-- ============================================================
CREATE OR REPLACE VIEW analytics.daily_stress_profile AS

WITH interval_labeled AS (

    SELECT
        *,

        DATE_TRUNC(
            'day',
            dispatch_interval - INTERVAL '8 hours'
        )::date AS trading_day,

        EXTRACT(
            HOUR FROM dispatch_interval - INTERVAL '8 hours'
        ) AS trading_hour

    FROM analytics.interval_analysis_base
),

daily_profile AS (

    SELECT
        trading_day,

        COUNT(*) AS total_intervals,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct,

        100.0 * COUNT(
            CASE
                WHEN high_demand THEN 1
            END
        ) / COUNT(*) AS high_demand_pct,

        AVG(energy_clearing_price) AS avg_energy_price,

        MAX(energy_clearing_price) AS max_energy_price,

        AVG(operational_demand) AS avg_operational_demand,

        AVG(total_injection_mwh) AS avg_injection_mwh,

        AVG(net_scada_mwh) AS avg_net_scada_mwh

    FROM interval_labeled

    GROUP BY trading_day
),

hourly_profile AS (

    SELECT
        trading_day,
        trading_hour,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level IN ('high', 'extreme') THEN 1
            END
        ) / COUNT(*) AS stress_pct,

        100.0 * COUNT(
            CASE
                WHEN price_stress_level = 'extreme' THEN 1
            END
        ) / COUNT(*) AS extreme_pct

    FROM interval_labeled

    GROUP BY
        trading_day,
        trading_hour
),

hourly_summary AS (

    SELECT
        trading_day,

        COUNT(*) AS total_hours,

        COUNT(
            CASE
                WHEN stress_pct = 100 THEN 1
            END
        ) AS hours_100pct_stress,

        COUNT(
            CASE
                WHEN extreme_pct >= 50 THEN 1
            END
        ) AS hours_50pct_plus_extreme

    FROM hourly_profile

    GROUP BY trading_day
),

daily_metrics AS (

    SELECT
        d.*,
        h.total_hours,
        h.hours_100pct_stress,
        h.hours_50pct_plus_extreme

    FROM daily_profile AS d

    LEFT JOIN hourly_summary AS h
        ON d.trading_day = h.trading_day
),

profile_thresholds AS (

    SELECT
        PERCENTILE_DISC(0.95)
            WITHIN GROUP (ORDER BY hours_100pct_stress)
            AS persistent_hours_threshold,

        PERCENTILE_DISC(0.95)
            WITHIN GROUP (ORDER BY hours_50pct_plus_extreme)
            AS extreme_hours_threshold,

        PERCENTILE_CONT(0.90)
            WITHIN GROUP (ORDER BY high_demand_pct)
            AS demand_heavy_threshold

    FROM daily_metrics
)

SELECT
    d.*,

    CASE
        WHEN d.hours_100pct_stress >= t.persistent_hours_threshold
            THEN TRUE
        ELSE FALSE
    END AS is_persistent_stress_day,

    CASE
        WHEN d.hours_50pct_plus_extreme >= t.extreme_hours_threshold
            THEN TRUE
        ELSE FALSE
    END AS is_extreme_heavy_day,

    CASE
        WHEN d.high_demand_pct >= t.demand_heavy_threshold
            THEN TRUE
        ELSE FALSE
    END AS is_demand_heavy_day

FROM daily_metrics AS d

CROSS JOIN profile_thresholds AS t;


-- ============================================================
-- 14. Validate daily stress profile flags
-- ============================================================
SELECT
    COUNT(*) AS total_days,

    COUNT(
        CASE WHEN is_persistent_stress_day THEN 1 END
    ) AS persistent_day_count,

    COUNT(
        CASE WHEN is_extreme_heavy_day THEN 1 END
    ) AS extreme_heavy_day_count,

    COUNT(
        CASE WHEN is_demand_heavy_day THEN 1 END
    ) AS demand_heavy_day_count,

    COUNT(
        CASE
            WHEN is_persistent_stress_day
             AND is_extreme_heavy_day
            THEN 1
        END
    ) AS persistent_and_extreme_count,

    COUNT(
        CASE
            WHEN is_persistent_stress_day
             AND is_demand_heavy_day
            THEN 1
        END
    ) AS persistent_and_demand_count,

    COUNT(
        CASE
            WHEN is_extreme_heavy_day
             AND is_demand_heavy_day
            THEN 1
        END
    ) AS extreme_and_demand_count,

    COUNT(
        CASE
            WHEN is_persistent_stress_day
             AND is_extreme_heavy_day
             AND is_demand_heavy_day
            THEN 1
        END
    ) AS all_three_count

FROM analytics.daily_stress_profile;


-- ============================================================
-- Final analytical findings
-- ============================================================

-- 1. Price stress was unevenly distributed across 2025.
--    July-August showed the highest monthly stress frequency,
--    with August standing out for both high-price and
--    extreme-price activity.

-- 2. Extreme-price activity was concentrated in a small number
--    of trading days rather than being evenly distributed.
--    The 25-27 August period accounted for a large share of
--    August's extreme-price intervals.

-- 3. Operational Demand was substantially higher during
--    high-price and extreme-price intervals than during
--    normal-price intervals.
--
--    However, high demand was not present in every major
--    stress event, so demand should be treated as an important
--    contextual factor rather than a complete explanation.

-- 4. Aggregate SCADA injection and net SCADA were higher during
--    high/extreme price contexts. The difference remained visible
--    in both means and medians and was not explained simply by
--    changes in facility count.

-- 5. Stress days showed different operational profiles.
--    Three non-exclusive analytical flags were therefore retained:
--
--      is_persistent_stress_day
--      is_extreme_heavy_day
--      is_demand_heavy_day
--
--    These flags may overlap and should not be interpreted as
--    mutually exclusive event types.


-- ============================================================
-- Analytical limitations
-- ============================================================

-- - The analysis covers one 2025 market year only.
--   Observed monthly patterns should not be described as
--   persistent seasonality without multi-year evidence.

-- - The analysis identifies associations, not causal relationships.
--   Higher demand or higher SCADA injection should not be described
--   as causing price stress.

-- - Market price data is missing for two 5-minute intervals.
--   These intervals are preserved in the canonical timeline and
--   remain in daily percentage denominators as non-stress intervals.

-- - Facility metadata comes from a current reference snapshot
--   rather than a verified historical 2025 dimension.
--   Historical facility status/capacity claims are therefore limited.

-- - Raw facility SCADA is preserved as signed Average MWh.
--   Positive values are interpreted as net Injection and negative
--   values as net Withdrawal. Aggregate SCADA measures should not
--   be described as complete WA generation totals.

-- - The stress and event-profile thresholds are analytical rules
--   derived from the 2025 distributions. They are not official
--   WEM market classifications.
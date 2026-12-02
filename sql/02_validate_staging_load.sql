-- ============================================================
-- P01 — 02_validate_staging_load.sql
-- Purpose:
-- Confirm that the four 2025 MVP staging tables contain the
-- expected number of loaded records after ingestion.
--
-- Expected counts are tied to the frozen 2025 MVP source set.
-- A CHECK result means the load or source inventory should be
-- investigated before downstream transformation.
-- ============================================================

WITH actual_counts AS (

    SELECT
        'operational_demand' AS table_name,
        COUNT(*) AS row_count
    FROM staging.operational_demand

    UNION ALL

    SELECT
        'market_clearing_price',
        COUNT(*)
    FROM staging.market_clearing_price

    UNION ALL

    SELECT
        'facility_reference',
        COUNT(*)
    FROM staging.facility_reference

    UNION ALL

    SELECT
        'facility_scada',
        COUNT(*)
    FROM staging.facility_scada
),

expected_counts AS (

    SELECT *
    FROM (
        VALUES
            (1, 'operational_demand',      105120::bigint),
            (2, 'market_clearing_price',   105118::bigint),
            (3, 'facility_reference',          176::bigint),
            (4, 'facility_scada',         7689600::bigint)
    ) AS expected(sort_order, table_name, expected_row_count)
)

SELECT
    a.table_name,
    a.row_count,
    e.expected_row_count,

    CASE
        WHEN a.row_count = e.expected_row_count THEN 'PASS'
        ELSE 'CHECK'
    END AS load_status

FROM actual_counts AS a

JOIN expected_counts AS e
    ON a.table_name = e.table_name

ORDER BY e.sort_order;

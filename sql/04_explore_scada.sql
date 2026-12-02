-- ============================================================
-- P01 — 04_explore_scada.sql
-- Facility SCADA exploratory analysis
--
-- Purpose:
-- Explore how the signed source field Average MWh behaves across
-- facilities, distinguish frequency from magnitude, and freeze
-- a safe MVP interpretation for downstream analytics.
--
-- Source grain:
--   one row = one dispatch interval x one facility
--
-- MVP handling:
--   positive Average MWh = net Injection direction
--   negative Average MWh = net Withdrawal direction
--   zero Average MWh     = zero signed interval value
--
-- Important:
-- - Preserve average_mwh as the signed source measure.
-- - Do not relabel the raw field as generation MW.
-- - Do not infer the physical/commercial cause of a signed value
--   from sign alone.
-- - facility_reference is a current snapshot and is used only
--   for clearly labelled descriptive enrichment.
-- ============================================================


-- ============================================================
-- 01. Negative SCADA records by current facility class
--
-- Question:
-- Are negative Average MWh records limited to one facility class?
-- ============================================================

SELECT
    r.facility_class,
    COUNT(*) AS negative_record_count,
    COUNT(DISTINCT s.facility_code) AS negative_facility_count
FROM staging.facility_scada AS s
LEFT JOIN staging.facility_reference AS r
    ON s.facility_code = r.facility_code
WHERE s.average_mwh < 0
GROUP BY r.facility_class
ORDER BY negative_record_count DESC;


-- Finding:
-- Negative records occur across multiple current facility classes.
-- Therefore, negative Average MWh should not be interpreted as a
-- behaviour unique to one facility type (for example, battery
-- charging) without additional evidence.


-- ============================================================
-- 02. Facilities with the most negative SCADA records
--
-- Question:
-- Which facilities most frequently record negative Average MWh,
-- and how large are those negative values?
--
-- Frequency and magnitude are intentionally kept separate.
-- ============================================================

SELECT
    s.facility_code,
    r.facility_class,
    r.participant_name,
    MIN(s.average_mwh) AS min_average_mwh,
    AVG(s.average_mwh) AS avg_negative_mwh,
    COUNT(*) AS negative_record_count
FROM staging.facility_scada AS s
LEFT JOIN staging.facility_reference AS r
    ON s.facility_code = r.facility_code
WHERE s.average_mwh < 0
GROUP BY
    s.facility_code,
    r.facility_class,
    r.participant_name
ORDER BY negative_record_count DESC
LIMIT 10;


-- Finding:
-- High negative-record frequency does not necessarily imply large
-- negative magnitude. TESLA_NORTHAM_G1 records negative values very
-- frequently but close to zero, while COLLIE_ESR1 shows fewer
-- negative intervals with much larger negative magnitudes.


-- ============================================================
-- 03. Positive / negative / zero pattern for selected facilities
--
-- Question:
-- How different are the directional SCADA patterns of
-- TESLA_NORTHAM_G1 and COLLIE_ESR1?
-- ============================================================

SELECT
    s.facility_code,

    CASE
        WHEN s.average_mwh > 0 THEN 'positive'
        WHEN s.average_mwh < 0 THEN 'negative'
        ELSE 'zero'
    END AS sign_group,

    COUNT(*) AS record_count

FROM staging.facility_scada AS s

WHERE s.facility_code IN (
    'TESLA_NORTHAM_G1',
    'COLLIE_ESR1'
)

GROUP BY
    s.facility_code,
    CASE
        WHEN s.average_mwh > 0 THEN 'positive'
        WHEN s.average_mwh < 0 THEN 'negative'
        ELSE 'zero'
    END

ORDER BY
    s.facility_code,
    sign_group;


-- Observed counts:
--
-- COLLIE_ESR1
--   negative : 53,589
--   positive : 49,260
--   zero     :  2,271
--
-- TESLA_NORTHAM_G1
--   negative : 104,839
--   positive :     279
--   zero     :       2
--
-- Each facility has 105,120 records, confirming one record for
-- every 5-minute interval in the 2025 analysis period.


-- ============================================================
-- Final findings and MVP modelling decision
-- ============================================================

-- 1. The sign of Average MWh carries useful directional information.
-- 2. Negative frequency and negative magnitude are different
--    analytical characteristics.
-- 3. Signed values alone do not establish the physical or commercial
--    cause of facility behaviour.
-- 4. Current facility-class/participant attributes are descriptive
--    enrichment only; they are not a verified historical 2025
--    facility dimension.
--
-- Keep staging.facility_scada.average_mwh unchanged as the original
-- signed source field.
--
-- Downstream interval-level analytics may derive:
--   total_injection_mwh
--   total_withdrawal_mwh
--   net_scada_mwh
--
-- Withdrawal remains negative by default so direction is preserved.
-- Absolute withdrawal magnitude should only be created for a specific
-- reporting question that requires magnitude without direction.

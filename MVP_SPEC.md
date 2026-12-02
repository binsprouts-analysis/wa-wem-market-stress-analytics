# P01 MVP Specification — WA WEM Operational Performance & Market Stress Analytics

Status: **FROZEN — MVP v1**
Frozen date: **2026-10-14**
Implementation target: PostgreSQL + Power BI
Analysis period: **2025 WEM market year**

## 1. Purpose

P01 answers:

> **When did the WA Wholesale Electricity Market experience unusually high price stress in the 2025 market year, and what demand and facility-SCADA conditions were associated with those intervals and trading days?**

Primary fictional stakeholder:

**Operations / Market Performance Manager at a WA energy organisation**

The project describes operational associations and reporting patterns. It does not make causal claims.

## 2. Frozen analysis period and trading-day convention

The implementation period is:

- first dispatch interval: **2025-01-01 08:00 AWST**
- last dispatch interval: **2026-01-01 07:55 AWST**
- interval frequency: **5 minutes**
- expected intervals: **105,120**
- WEM trading-day boundary used by this project: **08:00 AWST to 07:55 AWST the following calendar day**
- expected intervals per trading day: **288**
- expected trading days: **365**

For trading-day-aligned day/month/hour analysis:

`dispatch_interval - INTERVAL '8 hours'`

is used before date truncation or hour extraction.

## 3. Frozen MVP source inventory

All working source files are under `data/raw/`.

### Operational demand

File:

`OperationalDemandWithdrawal-2025.csv`

Staging table:

`staging.operational_demand`

Validated coverage:

- rows: **105,120**
- unique dispatch intervals: **105,120**
- missing 5-minute intervals: **0**
- duplicate dispatch intervals: **0**

### Market clearing price

File:

`MarketClearingPrices-2025.csv`

Staging table:

`staging.market_clearing_price`

Validated coverage:

- rows: **105,118**
- duplicate dispatch intervals: **0**
- missing price intervals: **2**
  - 2025-08-27 10:45
  - 2025-12-02 12:05

The two missing price records are not imputed.

### Facility SCADA

Files:

`FacilityScada-2025-01.csv` through `FacilityScada-2025-12.csv`

Staging table:

`staging.facility_scada`

Validated full-year result:

- rows: **7,689,600**
- unique dispatch intervals: **105,120**
- natural key: **(dispatch_interval, facility_code)**
- duplicate natural keys: **0**
- critical schema/continuity/null issues: **0**
- facility count varies by interval across the year; this is preserved rather than forced to a fixed facility set

Validation artifact:

`outputs/facility_scada_2025_validation.csv`

### Facility reference

File:

`facilities.csv`

Staging table:

`staging.facility_reference`

Validated reference:

- rows: **176**
- unique `facility_code`: **176**
- snapshot provenance is current relative to the analysis period, not a verified historical 2025 dimension

This file is used only for clearly labelled descriptive enrichment.

## 4. Canonical staging schemas

Created by:

`sql/01_create_staging_tables.sql`

### staging.operational_demand

Grain: one row per 5-minute dispatch interval  
Primary key: `dispatch_interval`

Fields:

- `dispatch_interval TIMESTAMP`
- `operational_demand NUMERIC`
- `unscheduled_operational_demand NUMERIC`
- `operational_withdrawal NUMERIC`
- `source_file TEXT`
- `extracted_at TIMESTAMP NULL`
- `loaded_at TIMESTAMP`

### staging.market_clearing_price

Grain: one row per available 5-minute dispatch interval  
Primary key: `dispatch_interval`

Fields:

- `dispatch_interval TIMESTAMP`
- `energy_clearing_price NUMERIC`
- `contingency_raise_clearing_price NUMERIC`
- `contingency_lower_clearing_price NUMERIC`
- `regulation_raise_clearing_price NUMERIC`
- `regulation_lower_clearing_price NUMERIC`
- `rocof_clearing_price NUMERIC`
- `failure_reason TEXT NULL`
- `source_file TEXT`
- `extracted_at TIMESTAMP NULL`
- `loaded_at TIMESTAMP`

### staging.facility_scada

Grain: one row per dispatch interval x facility  
Primary key: `(dispatch_interval, facility_code)`

Fields:

- `dispatch_interval TIMESTAMP`
- `facility_code TEXT`
- `average_mwh NUMERIC`
- `source_file TEXT`
- `extracted_at TIMESTAMP NULL`
- `loaded_at TIMESTAMP`

### staging.facility_reference

Grain: one row per facility in the current reference snapshot  
Primary key: `facility_code`

Fields:

- `facility_code TEXT`
- `participant_code TEXT`
- `participant_name TEXT`
- `facility_class TEXT`
- `system_size_mw NUMERIC NULL`
- `remaining_embedded_generator_capacity_mw NUMERIC NULL`
- `reference_extracted_at TIMESTAMP NULL`
- `loaded_at TIMESTAMP`

## 5. Frozen join map

### Demand to price

Base:

`staging.operational_demand d`

Join:

`LEFT JOIN staging.market_clearing_price p ON d.dispatch_interval = p.dispatch_interval`

Reason:

The complete demand timeline is preserved, including the two dispatch intervals with no price record.

### Facility SCADA to current facility reference

Base:

`staging.facility_scada s`

Join:

`LEFT JOIN staging.facility_reference r ON s.facility_code = r.facility_code`

Policy:

- preserve every historical SCADA record;
- unmatched metadata remains NULL;
- never INNER JOIN away a historical facility because the current reference does not contain it.

Known example:

`MUJA_G6` appears in historical 2025 SCADA but is absent from the current facility-reference snapshot.

### Market interval to SCADA interval

`analytics.market_interval_base m`

LEFT JOIN

`analytics.scada_interval_context s`

on `dispatch_interval`.

Both views are validated at one row per dispatch interval before the join.

## 6. SCADA measure semantics

### Raw source field

Canonical raw field:

`staging.facility_scada.average_mwh`

Rules:

- preserve the signed source value;
- do not rename the raw field to `generation_mw`;
- do not infer a facility's physical or commercial behaviour from sign alone;
- do not claim aggregate SCADA equals complete WA generation.

### Derived interval measures

In `analytics.scada_interval_context`:

`total_injection_mwh`

= sum of positive `average_mwh` values within the dispatch interval.

`total_withdrawal_mwh`

= sum of negative `average_mwh` values within the dispatch interval. It remains negative.

`net_scada_mwh`

= signed sum of all `average_mwh` values within the dispatch interval.

Identity:

`net_scada_mwh = total_injection_mwh + total_withdrawal_mwh`

Validated mismatch count: **0**.

## 7. Facility-reference policy

Allowed as current-reference descriptive enrichment:

- `facility_code`
- `participant_code`
- `participant_name`
- `facility_class`

Not allowed as historical 2025 facts in the MVP:

- current `system_size_mw` as 2025 capacity;
- current remaining embedded-generator capacity as 2025 capacity;
- current presence/absence as proof of 2025 facility status;
- historical capacity-utilisation KPIs derived from the current snapshot.

Fuel/technology mapping is not available in the tested reference and is excluded from the MVP.

## 8. Frozen analytical views

### analytics.market_interval_base

Created by:

`07_create_market_interval_base.sql`

Grain:

one row per 5-minute dispatch interval.

Validated:

- rows: **105,120**
- unique intervals: **105,120**
- duplicates: **0**
- missing price records preserved: **2**

Contains demand, price, availability, `price_stress_level`, and `high_demand`.

### analytics.scada_interval_context

Created by:

`08_explore_scada_interval_context.sql`

Grain:

one row per 5-minute dispatch interval.

Validated:

- rows: **105,120**
- facility-count identity mismatches: **0**
- net-SCADA identity mismatches: **0**

### analytics.interval_analysis_base

Created by:

`09_create_interval_analysis_base.sql`

Grain:

one row per 5-minute dispatch interval.

Validated:

- rows: **105,120**
- unique intervals: **105,120**
- duplicates: **0**
- missing SCADA context: **0**

This is the canonical interval-level dataset for business analysis and Power BI.

### analytics.daily_stress_profile

Created by:

`10_analyze_market_stress_patterns.sql`

Grain:

one row per WEM trading day.

Validated:

- trading days: **365**
- intervals per day: **288**
- hours per day: **24**
- incomplete days: **0**

This is the canonical daily-level stress dataset.

## 9. Frozen KPI and analytical rules

### Price stress

Thresholds are calculated from the 2025 Energy Clearing Price distribution.

- **normal**: available price < 2025 P90
- **high**: 2025 P90 <= available price < 2025 P99
- **extreme**: available price >= 2025 P99
- **missing_price**: no market-price row for that dispatch interval

Observed counts:

- normal: **94,603**
- high: **9,460**
- extreme: **1,055**
- missing_price: **2**

These are project analytical definitions, not official WEM classifications.

### High demand

`high_demand = operational_demand >= 2025 P90`

Observed:

- high demand: **10,512 intervals**
- normal demand: **94,608 intervals**

This is a contextual flag, not an official WEM threshold.

### Negative prices

Negative Energy Clearing Price intervals are preserved and analysed as a separate market condition.

Validated:

- negative-price intervals: **5,763**
- share of available price records: about **5.48%**
- minimum: **-208.20**
- average negative price: about **-19.03**

Negative price is not automatically labelled a data error or a separate generic "low-stress" category.

### Daily stress profile flags

The flags are non-exclusive and may overlap.

**Persistent stress day**

Threshold rule:

`hours_100pct_stress >= P95(hours_100pct_stress)`

2025 evaluated threshold: **3 hours**

Observed days: **29**

**Extreme-heavy day**

Threshold rule:

`hours_50pct_plus_extreme >= P95(hours_50pct_plus_extreme)`

2025 evaluated threshold: **1 hour**

Observed days: **32**

**Demand-heavy day**

Threshold rule:

`high_demand_pct >= P90(high_demand_pct)`

2025 evaluated threshold: about **28.68%**

Observed days: **37**

Overlap:

- persistent + extreme-heavy: **13**
- persistent + demand-heavy: **14**
- extreme-heavy + demand-heavy: **11**
- all three: **6**

The statistical rules, not rounded displayed threshold values, are implemented in the view.

## 10. Data-completeness rules

### Demand

Expected 105,120 intervals. Missing critical demand intervals are not accepted.

### Price

Two missing records are known and preserved as `missing_price`.

No price imputation is performed.

Daily percentages keep all 288 dispatch intervals in the denominator. A missing-price interval is preserved but is not counted as high/extreme stress.

### SCADA

Expected full trading-year interval coverage is required before interval-level aggregation.

Monthly schema continuity, natural-key duplicates, missing intervals and critical nulls are checked before load/use.

### Facility reference

Metadata mismatch does not remove historical facts.

Current-reference nulls and unmatched facility codes are treated as metadata limitations, not SCADA data loss.

## 11. Reproducible implementation sequence

Prerequisite:

Create a local PostgreSQL database named `p01_wem_analysis`.

Then:

1. Place immutable source files under `data/raw/`.
2. Use `scripts/00_download_facility_scada_2025.py` when the 12 monthly SCADA files need to be reacquired.
3. Run source profiling:
   - `01_profile_operational_demand.py`
   - `02_profile_market_prices.py`
   - `03_profile_facility_scada.py`
   - `04_profile_facilities_and_join.py`
4. Run `05_validate_facility_scada_2025.py`; resolve any critical CHECK before database loading.
5. Run `sql/01_create_staging_tables.sql`.
6. Run `scripts/06_load_staging_postgres.py`.
7. Run `sql/02_validate_staging_load.sql`; all frozen row-count checks should PASS.
8. Run `sql/03_understand_source_grain.sql`.
9. Run exploratory/freeze SQL:
   - `04_explore_scada.sql`
   - `05_explore_market_price.sql`
   - `06_explore_operational_demand.sql`
10. Build and validate analytics views in order:
    - `07_create_market_interval_base.sql`
    - `08_explore_scada_interval_context.sql`
    - `09_create_interval_analysis_base.sql`
11. Run `10_analyze_market_stress_patterns.sql` to create/validate `analytics.daily_stress_profile` and reproduce the core findings.
12. Use `analytics.interval_analysis_base` and `analytics.daily_stress_profile` as the Power BI handoff sources.

## 12. Frozen MVP findings available for communication

1. Price stress was unevenly distributed across 2025; July-August were elevated, with August standing out for extreme-price activity.
2. Much of August's extreme-price activity was concentrated in the 25-27 August trading-day cluster.
3. Demand was substantially higher during high/extreme price contexts, but high demand was not present in every major stress event.
4. Aggregate SCADA injection and net SCADA were higher in high/extreme price contexts; this pattern remained visible in both means and medians and was not explained simply by more facilities being represented.
5. Major stress days displayed different combinations of persistence, extreme-price concentration and demand intensity.

## 13. Assumptions and exclusions

- one market year is insufficient to claim persistent seasonality;
- associations are not causal findings;
- no machine learning or price forecasting in the MVP;
- no outage analysis in the MVP;
- no fuel-mix analysis in the MVP;
- no historical capacity-utilisation claims from current facility metadata;
- no imputation of the two missing price records;
- no claim that aggregate SCADA is complete WA generation;
- no claim that a negative facility SCADA value uniquely identifies battery charging or another physical cause.

## 14. Skill-ownership checkpoint

The coached build has verified that the user can explain, at the intended junior-analyst level:

- the grain and key of demand, price, SCADA and facility-reference data;
- why demand is the left-side canonical interval timeline;
- why facility SCADA must be aggregated before joining to an interval-level market table;
- why `(dispatch_interval, facility_code)` is a composite key for raw SCADA;
- why raw source fields and derived analytical measures should be distinguished;
- why price/demand/event thresholds need documented definitions;
- why a current facility-reference snapshot creates historical interpretation risk;
- how conditional aggregation, percentiles, CTEs, LEFT JOINs and grouped validation are used in this project.

Perfect syntax recall is not required. The ownership criterion is the ability to reconstruct and explain the analytical logic with limited support.

## 15. Power BI handoff

Power BI should start from the frozen analytical contract rather than creating new business logic ad hoc.

Primary sources:

- `analytics.interval_analysis_base`
- `analytics.daily_stress_profile`

Initial MVP reporting pages:

1. **Executive Overview**
   - peak/average demand;
   - average/median price;
   - stress interval count/share;
   - monthly stress trend;
   - data-completeness note.

2. **Market Stress**
   - high vs extreme frequency;
   - daily persistence;
   - selected event/day profile;
   - demand context.

3. **SCADA Context**
   - injection / withdrawal / net SCADA;
   - stress vs normal comparisons;
   - facility-count context;
   - selected facility drill-down only where metadata limitations are clear.

4. **Data Quality / Methodology**
   - source coverage;
   - two missing price records;
   - current-reference caveat;
   - KPI definitions and limitations.

New analytical branches should be deferred unless they are necessary to the MVP story or expose a material data-quality issue.

# WA Wholesale Electricity Market — Operational Performance & Market Stress Analytics

## Project overview

This portfolio project analyses the 2025 WA Wholesale Electricity Market (WEM) using AEMO public data, PostgreSQL and Power BI.

**Stack:** PostgreSQL · SQL · Python · Power BI · DAX

The project was designed for a fictional **Operations / Market Performance Manager at a WA energy organisation** who needs a reliable way to identify periods of unusual price stress and understand the demand and facility-SCADA conditions associated with those periods.

### Business question

> **When did the WA Wholesale Electricity Market experience unusually high price stress in the 2025 market year, and what demand and facility-SCADA conditions were associated with those intervals and trading days?**

The analysis describes observed associations and reporting patterns. It does not make causal claims.

## Scope

Analysis period:

- 2025-01-01 08:00 AWST to 2026-01-01 07:55 AWST
- 5-minute dispatch intervals
- 105,120 canonical intervals
- 365 WEM trading days
- trading day defined as 08:00 AWST to 07:55 AWST the following day

Core sources:

- Operational Demand / Withdrawal
- Market Clearing Prices
- Facility SCADA
- current facility reference snapshot for limited descriptive enrichment

Excluded from MVP v1:

- outages
- fuel-mix analysis
- historical capacity-utilisation analysis
- forecasting / machine learning

See [MVP_SPEC.md](MVP_SPEC.md) for the frozen analytical contract.

## Key findings

1. **Market stress peaked in August.** Stress intervals accounted for about **19.0%** of August trading intervals.
2. **The three highest-stress trading days were 25–27 August.** The 27 August trading day recorded about **92.4%** stressed intervals.
3. **Higher price-stress levels were associated with higher operational demand.** Average operational demand increased from about **2,034 MW** in normal intervals to **2,721 MW** in high-stress intervals and **2,906 MW** in extreme-stress intervals.
4. **High-demand conditions were much more common during stressed price intervals.** High-demand share rose from about **6.3%** in normal intervals to **41.9%** in high-stress intervals and **53.4%** in extreme-stress intervals.
5. **SCADA context also changed with price stress.** Average aggregate injection and net SCADA were higher in high/extreme contexts, while the average number of observed facilities remained broadly stable at about 73.
6. **Stress persistence and price severity were not interchangeable.** Daily stress-share and maximum daily price showed different event profiles.
7. **Daily stress flags overlapped.** The final daily profile identified 29 persistent-stress days, 32 extreme-heavy days and 37 demand-heavy days; these categories are non-exclusive.

## Dashboard

The Power BI MVP contains four pages.

### 1. Executive Overview

- stress-share KPI
- extreme-interval count
- average energy price
- average operational demand
- monthly market-stress trend
- top five stress trading days
- trading-day slicer

![Executive Overview](assets/01_executive_overview.png)

### 2. Market Stress

- average operational demand by price-stress level
- high-demand share by price-stress level
- daily stress persistence vs price severity
- daily stress-flag counts

![Market Stress](assets/02_market_stress.png)

### 3. SCADA Context

- average injection by price-stress level
- average net SCADA by price-stress level
- average withdrawal by price-stress level
- average observed facility count by price-stress level

![SCADA Context](assets/03_scada_context.png)

### 4. Data Quality & Methodology

- canonical interval and price-record counts
- missing-price coverage
- trading-day count
- analytical definitions
- interpretation limits

![Data Quality & Methodology](assets/04_data_quality_methodology.png)

## Data pipeline and analytical model

The implementation uses a staged PostgreSQL workflow.

### Staging tables

- `staging.operational_demand`
- `staging.market_clearing_price`
- `staging.facility_scada`
- `staging.facility_reference`

### Canonical analytics views

- `analytics.market_interval_base`
- `analytics.scada_interval_context`
- `analytics.interval_analysis_base`
- `analytics.daily_stress_profile`

The demand timeline is the canonical interval base. Market price is left-joined so the two missing price records remain visible rather than being silently dropped.

Facility SCADA is first aggregated from **dispatch interval × facility** grain to interval grain before it is joined to market data.

## Power BI model

Primary imported sources:

- `analytics.interval_analysis_base` → `FactInterval`
- `analytics.daily_stress_profile` → `FactDailyStress`

Supporting dimensions:

- `DimTradingDay` for common date filtering
- `DimStressLevel` for semantic stress-level ordering
- `DimDailyFlag` as a disconnected helper dimension for daily-flag comparison

Core reporting logic is kept in SQL where it belongs; DAX is used for reporting measures, filter-context calculations and presentation logic.

Examples include:

- Total Intervals
- Stress Intervals / Stress %
- Extreme Intervals
- Missing Price Intervals
- High Demand Intervals / High Demand %
- Average Operational Demand
- Average Energy Price
- Average Injection / Withdrawal / Net SCADA
- daily stress-flag counts

Important Power BI outputs were reconciled against the SQL baseline before dashboard completion.

## Analytical definitions

### Price stress

Project-specific 2025 percentile rules:

- **normal**: available Energy Clearing Price below 2025 P90 (**$136.05/MWh**)
- **high**: P90 to below P99 (**$136.05 to <$254.32/MWh**)
- **extreme**: P99 and above (**>= $254.32/MWh**)
- **missing_price**: no price record for the dispatch interval

These are analytical definitions for this project, not official WEM classifications.

### High demand

`operational_demand >= 2025 P90`, evaluated at approximately **2,800.77 MW** for the 2025 dataset.

This is also a project-specific contextual flag.

### SCADA semantics

The signed source field is preserved.

- positive values contribute to `total_injection_mwh`
- negative values contribute to `total_withdrawal_mwh` and remain negative
- signed total becomes `net_scada_mwh`

SCADA aggregates reflect included facilities and are **not** described as complete WA generation.

## Data quality

Validated coverage:

- Operational demand: **105,120** intervals, no missing canonical intervals
- Market price: **105,118** records, **2 missing**
- Facility SCADA: **7,689,600** facility-interval rows
- Final interval analytical base: **105,120** unique intervals
- Daily stress profile: **365** complete trading days

Known missing market-price timestamps:

- 2025-08-27 10:45
- 2025-12-02 12:05

They are preserved and not imputed.

The current facility-reference file is treated as a present-day descriptive snapshot, not as a verified historical 2025 dimension. Historical SCADA facts are never removed because current metadata is missing.

## Limitations

- One market year is insufficient to establish persistent seasonality.
- Observed relationships are associations, not causal evidence.
- The two missing market-price records are not imputed.
- Current facility metadata is not treated as historical capacity/status evidence.
- Aggregate SCADA is not complete WA generation.
- Negative SCADA values are not assigned a unique physical interpretation from sign alone.
- Outage, fuel-mix and forecasting analysis are outside MVP v1.

## Reproducing the analysis

Prerequisites:

- Python dependencies from `requirements.txt`
- PostgreSQL database named `p01_wem_analysis`
- AEMO WEM public source files placed under `data/raw/`

The raw source CSVs are intentionally not committed to this repository because the monthly Facility SCADA files are large. The repository includes the expected filenames and a downloader for the 12 monthly 2025 SCADA files in `scripts/00_download_facility_scada_2025.py`.

1. Prepare the source files under `data/raw/` as documented in `data/raw/README.md`.
2. Run the source-profiling and SCADA-validation scripts in `scripts/`.
3. Run `sql/01_create_staging_tables.sql`.
4. Run `scripts/06_load_staging_postgres.py`.
5. Run `sql/02_validate_staging_load.sql`.
6. Run SQL files `03` through `06` for grain validation and source exploration.
7. Build analytics views in order with SQL files `07`, `08` and `09`.
8. Run `sql/10_analyze_market_stress_patterns.sql`.
9. Use `analytics.interval_analysis_base` and `analytics.daily_stress_profile` as the Power BI sources.

See [MVP_SPEC.md](MVP_SPEC.md) for the full reproducible sequence, schemas, join rules and KPI definitions.

## Repository structure

```text
.
├── README.md
├── MVP_SPEC.md
├── requirements.txt
├── assets/
│   ├── 01_executive_overview.png
│   ├── 02_market_stress.png
│   ├── 03_scada_context.png
│   └── 04_data_quality_methodology.png
├── data/
│   └── raw/
│       └── README.md
├── outputs/
│   └── facility_scada_2025_validation.csv
├── scripts/
│   ├── 00_download_facility_scada_2025.py
│   ├── 01_profile_operational_demand.py
│   ├── 02_profile_market_prices.py
│   ├── 03_profile_facility_scada.py
│   ├── 04_profile_facilities_and_join.py
│   ├── 05_validate_facility_scada_2025.py
│   └── 06_load_staging_postgres.py
└── sql/
    ├── 01_create_staging_tables.sql
    ├── 02_validate_staging_load.sql
    ├── 03_understand_source_grain.sql
    ├── 04_explore_scada.sql
    ├── 05_explore_market_price.sql
    ├── 06_explore_operational_demand.sql
    ├── 07_create_market_interval_base.sql
    ├── 08_explore_scada_interval_context.sql
    ├── 09_create_interval_analysis_base.sql
    └── 10_analyze_market_stress_patterns.sql
```

## Skills demonstrated

- PostgreSQL
- SQL data modelling and validation
- grain / key reasoning
- LEFT JOIN and preservation of incomplete source coverage
- CTEs and conditional aggregation
- percentile-based analytical rules
- window functions
- Python source acquisition, profiling and validation
- Power BI data modelling
- DAX measures and filter context
- dashboard design and SQL-to-dashboard QA
- analytical communication and limitation management

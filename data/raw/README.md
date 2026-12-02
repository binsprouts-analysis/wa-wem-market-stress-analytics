# Raw data

Raw AEMO source CSVs are intentionally excluded from this repository because the 2025 Facility SCADA files are large.

Expected filenames:

- `OperationalDemandWithdrawal-2025.csv`
- `MarketClearingPrices-2025.csv`
- `facilities.csv`
- `FacilityScada-2025-01.csv` through `FacilityScada-2025-12.csv`

All files are AEMO WEM public-data inputs used for this portfolio project.

## Facility SCADA

Run:

```bash
python scripts/00_download_facility_scada_2025.py
```

The script downloads the 12 monthly 2025 Facility SCADA CSV files into this directory and validates download size when the server provides a Content-Length header.

## Other source files

Obtain the 2025 Operational Demand / Withdrawal, 2025 Market Clearing Prices, and current facility-reference CSVs from the AEMO WEM public-data source and place them here using the exact filenames above.

The analytical pipeline preserves the two known missing market-price intervals rather than imputing them.

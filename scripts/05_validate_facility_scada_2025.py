from pathlib import Path

import pandas as pd


# --------------------------------------------------
# Paths
# --------------------------------------------------

RAW_DIR = Path("data/raw")
OUTPUT_DIR = Path("outputs")

OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

files = sorted(RAW_DIR.glob("FacilityScada-2025-*.csv"))


# --------------------------------------------------
# Expected schema
# --------------------------------------------------

EXPECTED_COLUMNS = [
    "Dispatch Interval",
    "Facility Code",
    "Average MWh",
    "Extracted At",
]


# --------------------------------------------------
# Check source files
# --------------------------------------------------

print("\n=== FILE CHECK ===")
print("SCADA files found:", len(files))

for file in files:
    print(file.name)

if len(files) != 12:
    raise ValueError(
        f"Expected 12 monthly SCADA files, but found {len(files)}."
    )


# --------------------------------------------------
# Validate each monthly file
# --------------------------------------------------

results = []

all_interval_ranges = []

for file in files:

    print(f"\n{'=' * 60}")
    print("Processing:", file.name)
    print("=" * 60)

    df = pd.read_csv(file)

    # ----------------------------------------------
    # Schema
    # ----------------------------------------------

    schema_ok = df.columns.tolist() == EXPECTED_COLUMNS

    # ----------------------------------------------
    # Data types
    # ----------------------------------------------

    df["Dispatch Interval"] = pd.to_datetime(
        df["Dispatch Interval"],
        dayfirst=True,
        errors="coerce",
    )

    df["Average MWh"] = pd.to_numeric(
        df["Average MWh"],
        errors="coerce",
    )

    # ----------------------------------------------
    # Basic counts
    # ----------------------------------------------

    row_count = len(df)

    unique_intervals = df["Dispatch Interval"].nunique()

    unique_facilities = df["Facility Code"].nunique()

    duplicate_keys = df.duplicated(
        subset=["Dispatch Interval", "Facility Code"]
    ).sum()

    # ----------------------------------------------
    # Null / parsing checks
    # ----------------------------------------------

    null_dispatch_interval = df["Dispatch Interval"].isna().sum()
    null_facility_code = df["Facility Code"].isna().sum()
    null_average_mwh = df["Average MWh"].isna().sum()

    # ----------------------------------------------
    # Date coverage
    # ----------------------------------------------

    start = df["Dispatch Interval"].min()
    end = df["Dispatch Interval"].max()

    expected_intervals = pd.date_range(
        start=start,
        end=end,
        freq="5min",
    )

    actual_intervals = pd.DatetimeIndex(
        df["Dispatch Interval"].dropna().unique()
    )

    missing_intervals = expected_intervals.difference(
        actual_intervals
    )

    # ----------------------------------------------
    # Rows per facility
    # ----------------------------------------------

    rows_per_facility = (
        df.groupby("Facility Code")
        .size()
    )

    min_rows_per_facility = rows_per_facility.min()
    max_rows_per_facility = rows_per_facility.max()

    expected_rectangular_rows = (
        unique_intervals * unique_facilities
    )

    rectangular = (
        expected_rectangular_rows == row_count
        and min_rows_per_facility == max_rows_per_facility
    )

    # ----------------------------------------------
    # Value checks
    # ----------------------------------------------

    negative_values = (df["Average MWh"] < 0).sum()
    zero_values = (df["Average MWh"] == 0).sum()

    min_mwh = df["Average MWh"].min()
    max_mwh = df["Average MWh"].max()

    # ----------------------------------------------
    # Extracted At
    # ----------------------------------------------

    extracted_at_non_null = df["Extracted At"].notna().sum()

    # ----------------------------------------------
    # Store range for cross-file continuity check
    # ----------------------------------------------

    all_interval_ranges.append(
        {
            "file": file.name,
            "start": start,
            "end": end,
        }
    )

    # ----------------------------------------------
    # Save summary row
    # ----------------------------------------------

    results.append(
        {
            "file": file.name,
            "rows": row_count,
            "schema_ok": schema_ok,
            "start": start,
            "end": end,
            "unique_intervals": unique_intervals,
            "unique_facilities": unique_facilities,
            "duplicate_keys": duplicate_keys,
            "missing_intervals": len(missing_intervals),
            "null_dispatch_interval": null_dispatch_interval,
            "null_facility_code": null_facility_code,
            "null_average_mwh": null_average_mwh,
            "min_rows_per_facility": min_rows_per_facility,
            "max_rows_per_facility": max_rows_per_facility,
            "rectangular": rectangular,
            "negative_values": negative_values,
            "zero_values": zero_values,
            "min_average_mwh": min_mwh,
            "max_average_mwh": max_mwh,
            "extracted_at_non_null": extracted_at_non_null,
        }
    )

    print("Rows:", row_count)
    print("Intervals:", unique_intervals)
    print("Facilities:", unique_facilities)
    print("Duplicate keys:", duplicate_keys)
    print("Missing intervals:", len(missing_intervals))
    print("Null Average MWh:", null_average_mwh)
    print("Rectangular:", rectangular)
    print("Negative values:", negative_values)
    print("Zero values:", zero_values)


# --------------------------------------------------
# Create validation report
# --------------------------------------------------

summary = pd.DataFrame(results)

summary_file = OUTPUT_DIR / "facility_scada_2025_validation.csv"

summary.to_csv(
    summary_file,
    index=False,
)

print("\n=== VALIDATION SUMMARY ===")
print(summary.to_string(index=False))

print(
    "\nValidation report saved to:",
    summary_file,
)


# --------------------------------------------------
# Cross-file continuity check
# --------------------------------------------------

ranges = pd.DataFrame(all_interval_ranges)
ranges = ranges.sort_values("start").reset_index(drop=True)

print("\n=== MONTH-TO-MONTH CONTINUITY ===")

for i in range(1, len(ranges)):

    previous_end = ranges.loc[i - 1, "end"]
    current_start = ranges.loc[i, "start"]

    expected_next = previous_end + pd.Timedelta(minutes=5)

    status = (
        "OK"
        if current_start == expected_next
        else "CHECK"
    )

    print(
        ranges.loc[i - 1, "file"],
        "->",
        ranges.loc[i, "file"],
        status,
    )


# --------------------------------------------------
# Overall result
# --------------------------------------------------

critical_issues = (
    (~summary["schema_ok"]).sum()
    + summary["duplicate_keys"].sum()
    + summary["missing_intervals"].sum()
    + summary["null_dispatch_interval"].sum()
    + summary["null_facility_code"].sum()
    + summary["null_average_mwh"].sum()
)

print("\n=== OVERALL RESULT ===")

if critical_issues == 0:
    print("PASS: No critical SCADA data-quality issues found.")
else:
    print(
        "CHECK:",
        critical_issues,
        "critical issue(s) require investigation."
    )
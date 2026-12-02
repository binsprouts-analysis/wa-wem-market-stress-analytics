import pandas as pd

file_path = "data/raw/FacilityScada-2025-01.csv"

df = pd.read_csv(file_path)

print("\n=== BASIC STRUCTURE ===")
print("Rows:", len(df))
print("Columns:", len(df.columns))
print(df.columns.tolist())

# --------------------------------------------------
# Data types
# --------------------------------------------------
df["Dispatch Interval"] = pd.to_datetime(
    df["Dispatch Interval"],
    dayfirst=True,
    errors="coerce"
)

df["Average MWh"] = pd.to_numeric(
    df["Average MWh"],
    errors="coerce"
)

# --------------------------------------------------
# Date coverage
# --------------------------------------------------
print("\n=== DATE COVERAGE ===")
print("Start:", df["Dispatch Interval"].min())
print("End:", df["Dispatch Interval"].max())

# --------------------------------------------------
# Grain / composite key
# --------------------------------------------------
duplicate_keys = df.duplicated(
    subset=["Dispatch Interval", "Facility Code"]
).sum()

print("\n=== COMPOSITE KEY CHECK ===")
print("Duplicate Interval + Facility Code:", duplicate_keys)

# --------------------------------------------------
# Facility / interval counts
# --------------------------------------------------
facility_count = df["Facility Code"].nunique()
interval_count = df["Dispatch Interval"].nunique()

print("\n=== FACILITY / INTERVAL COUNTS ===")
print("Unique facilities:", facility_count)
print("Unique intervals:", interval_count)
print("Expected rows if complete:", facility_count * interval_count)
print("Actual rows:", len(df))

# --------------------------------------------------
# Rows per facility
# --------------------------------------------------
rows_per_facility = (
    df.groupby("Facility Code")
      .size()
)

print("\n=== ROWS PER FACILITY ===")
print("Minimum:", rows_per_facility.min())
print("Maximum:", rows_per_facility.max())

# --------------------------------------------------
# Nulls
# --------------------------------------------------
print("\n=== NULL CHECK ===")
print(df.isna().sum())

# --------------------------------------------------
# SCADA value summary
# --------------------------------------------------
print("\n=== AVERAGE MWh SUMMARY ===")
print(df["Average MWh"].describe())

print(
    "Negative values:",
    (df["Average MWh"] < 0).sum()
)

print(
    "Zero values:",
    (df["Average MWh"] == 0).sum()
)
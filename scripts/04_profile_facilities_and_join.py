import pandas as pd

facility_file = "data/raw/facilities.csv"

facilities = pd.read_csv(facility_file)

print("\n=== BASIC STRUCTURE ===")
print("Rows:", len(facilities))
print("Columns:", len(facilities.columns))
print(facilities.columns.tolist())

print("\n=== FIRST 5 ROWS ===")
print(facilities.head())

print("\n=== DATA TYPES ===")
print(facilities.dtypes)

print("\n=== FACILITY CODE CHECK ===")
print("Unique Facility Codes:", facilities["Facility Code"].nunique())
print(
    "Duplicate Facility Codes:",
    facilities["Facility Code"].duplicated().sum()
)

print("\n=== NULL CHECK ===")
print(facilities.isna().sum())

print("\n=== FACILITY CLASS VALUES ===")
print(facilities["Facility Class"].value_counts(dropna=False))

print("\n=== SYSTEM SIZE SUMMARY ===")
print(facilities["System Size (MW)"].describe())

# --------------------------------------------------
# SCADA -> facilities join validation
# --------------------------------------------------

scada_file = "data/raw/FacilityScada-2025-01.csv"
scada = pd.read_csv(scada_file)

joined = scada.merge(
    facilities,
    on="Facility Code",
    how="left",
    indicator=True
)

print("\n=== SCADA / FACILITIES JOIN CHECK ===")
print(joined["_merge"].value_counts())

print("\n=== UNMATCHED FACILITY CODES ===")
print(
    joined.loc[
        joined["_merge"] == "left_only",
        "Facility Code"
    ].drop_duplicates().tolist()
)

match_rate = (
    (joined["_merge"] == "both").mean() * 100
)

print("\nRow-level match rate:", round(match_rate, 2), "%")
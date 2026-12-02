import pandas as pd

file_path = "data/raw/MarketClearingPrices-2025.csv"

df = pd.read_csv(file_path)

# --------------------------------------------------
# 1. Basic structure
# --------------------------------------------------
print("\n=== BASIC STRUCTURE ===")
print("Rows:", len(df))
print("Columns:", len(df.columns))
print(df.columns.tolist())

# --------------------------------------------------
# 2. Convert data types
# --------------------------------------------------
df["Dispatch Interval"] = pd.to_datetime(
    df["Dispatch Interval"],
    dayfirst=True,
    errors="coerce"
)

price_columns = [
    "Energy Clearing Price",
    "Contingency Raise Clearing Price",
    "Contingency Lower Clearing Price",
    "Regulation Raise Clearing Price",
    "Regulation Lower Clearing Price",
    "RoCoF Clearing Price"
]

for column in price_columns:
    df[column] = pd.to_numeric(df[column], errors="coerce")

# --------------------------------------------------
# 3. Date coverage and interval completeness
# --------------------------------------------------
print("\n=== DATE COVERAGE ===")
print("Start:", df["Dispatch Interval"].min())
print("End:", df["Dispatch Interval"].max())

expected_intervals = pd.date_range(
    start=df["Dispatch Interval"].min(),
    end=df["Dispatch Interval"].max(),
    freq="5min"
)

actual_intervals = pd.DatetimeIndex(
    df["Dispatch Interval"].dropna()
)

missing_intervals = expected_intervals.difference(actual_intervals)

print("\n=== INTERVAL CHECK ===")
print("Rows:", len(df))
print("Expected intervals:", len(expected_intervals))
print("Duplicate intervals:", df["Dispatch Interval"].duplicated().sum())
print("Missing intervals:", len(missing_intervals))

if len(missing_intervals) > 0:
    print("Missing timestamps:")
    print(missing_intervals)

# --------------------------------------------------
# 4. Nulls
# --------------------------------------------------
print("\n=== NULL CHECK ===")
print(df.isna().sum())

# --------------------------------------------------
# 5. Energy price summary
# --------------------------------------------------
print("\n=== ENERGY PRICE SUMMARY ===")
print(df["Energy Clearing Price"].describe())

print(
    "Negative price intervals:",
    (df["Energy Clearing Price"] < 0).sum()
)

print(
    "Price > $500 intervals:",
    (df["Energy Clearing Price"] > 500).sum()
)

# --------------------------------------------------
# 6. Failure reasons
# --------------------------------------------------
print("\n=== FAILURE REASON ===")
print(df["Failure Reason"].value_counts(dropna=False))

# --------------------------------------------------
# 7. Compare with operational demand intervals
# --------------------------------------------------

demand_file = "data/raw/OperationalDemandWithdrawal-2025.csv"

demand_df = pd.read_csv(demand_file)

demand_df["Dispatch Interval"] = pd.to_datetime(
    demand_df["Dispatch Interval"],
    dayfirst=True,
    errors="coerce"
)

comparison = demand_df[["Dispatch Interval"]].merge(
    df[["Dispatch Interval"]],
    on="Dispatch Interval",
    how="outer",
    indicator=True
)

print("\n=== DEMAND / PRICE JOIN CHECK ===")
print(comparison["_merge"].value_counts())

print("\nIntervals without price data:")
print(
    comparison.loc[
        comparison["_merge"] == "left_only",
        "Dispatch Interval"
    ]
)
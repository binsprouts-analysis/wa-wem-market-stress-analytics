import pandas as pd

file_path = "data/raw/OperationalDemandWithdrawal-2025.csv"

df = pd.read_csv(file_path)

# --------------------------------------------------
# 1. Basic structure
# --------------------------------------------------
print("\n=== BASIC STRUCTURE ===")
print("Rows:", len(df))
print("Columns:", len(df.columns))
print("\nColumn names:")
print(df.columns.tolist())

# --------------------------------------------------
# 2. Convert data types
# --------------------------------------------------
df["Dispatch Interval"] = pd.to_datetime(
    df["Dispatch Interval"],
    dayfirst=True,
    errors="coerce"
)

numeric_columns = [
    "Operational Demand",
    "Unscheduled Operational Demand",
    "Operational Withdrawal"
]

for column in numeric_columns:
    df[column] = pd.to_numeric(df[column], errors="coerce")

print("\n=== DATA TYPES ===")
print(df.dtypes)

# --------------------------------------------------
# 3. Date coverage
# --------------------------------------------------
print("\n=== DATE COVERAGE ===")
print("Start:", df["Dispatch Interval"].min())
print("End:", df["Dispatch Interval"].max())

# --------------------------------------------------
# 4. Expected vs actual intervals
# --------------------------------------------------
expected_intervals = pd.date_range(
    start=df["Dispatch Interval"].min(),
    end=df["Dispatch Interval"].max(),
    freq="5min"
)

print("\n=== INTERVAL CHECK ===")
print("Actual rows:", len(df))
print("Expected 5-minute intervals:", len(expected_intervals))

# --------------------------------------------------
# 5. Duplicate intervals
# --------------------------------------------------
duplicate_count = df["Dispatch Interval"].duplicated().sum()

print("\n=== DUPLICATE CHECK ===")
print("Duplicate Dispatch Intervals:", duplicate_count)

# --------------------------------------------------
# 6. Missing intervals
# --------------------------------------------------
actual_intervals = pd.DatetimeIndex(df["Dispatch Interval"].dropna())
missing_intervals = expected_intervals.difference(actual_intervals)

print("\n=== MISSING INTERVAL CHECK ===")
print("Missing intervals:", len(missing_intervals))

if len(missing_intervals) > 0:
    print(missing_intervals[:20])

# --------------------------------------------------
# 7. Null values
# --------------------------------------------------
print("\n=== NULL CHECK ===")
print(df.isna().sum())

# --------------------------------------------------
# 8. Numeric summary
# --------------------------------------------------
print("\n=== NUMERIC SUMMARY ===")
print(df[numeric_columns].describe())

# --------------------------------------------------
# 9. Check relationship between demand columns
# --------------------------------------------------
df["relationship_difference"] = (
    df["Unscheduled Operational Demand"]
    - df["Operational Demand"]
    - df["Operational Withdrawal"]
)

tolerance = 0.011

relationship_errors = (
    df["relationship_difference"].abs() > tolerance
).sum()

print("\n=== RELATIONSHIP CHECK ===")
print(
    "Rows where "
    "Unscheduled Demand - Operational Demand "
    "does not match Operational Withdrawal:",
    relationship_errors
)

print(
    "Maximum difference:",
    df["relationship_difference"].abs().max()
)
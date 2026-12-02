from pathlib import Path
from datetime import datetime
from getpass import getpass
import csv

import psycopg


# --------------------------------------------------
# Configuration
# --------------------------------------------------

RAW_DIR = Path("data/raw")

DB_NAME = "p01_wem_analysis"
DB_HOST = "localhost"
DB_PORT = 5432

DB_USER = input("PostgreSQL username [postgres]: ").strip() or "postgres"
DB_PASSWORD = getpass("PostgreSQL password: ")


# --------------------------------------------------
# Helpers
# --------------------------------------------------

def blank_to_none(value):
    if value is None:
        return None

    value = value.strip()

    return value if value != "" else None


def parse_datetime(value):
    value = blank_to_none(value)

    if value is None:
        return None

    formats = [
        # ISO-style
        "%Y-%m-%d %H:%M:%S",
        "%Y-%m-%d %H:%M",

        # AEMO day-first style
        "%d/%m/%Y %H:%M:%S",
        "%d/%m/%Y %H:%M",
    ]

    for fmt in formats:
        try:
            return datetime.strptime(value, fmt)
        except ValueError:
            pass

    raise ValueError(f"Unable to parse datetime: {value}")


def open_csv(file_path):
    return open(
        file_path,
        "r",
        encoding="utf-8-sig",
        newline="",
    )


# --------------------------------------------------
# Demand
# --------------------------------------------------

def load_operational_demand(conn):

    file_path = RAW_DIR / "OperationalDemandWithdrawal-2025.csv"

    print("\nLoading:", file_path.name)

    with open_csv(file_path) as f:

        reader = csv.DictReader(f)

        with conn.cursor().copy(
            """
            COPY staging.operational_demand (
                dispatch_interval,
                operational_demand,
                unscheduled_operational_demand,
                operational_withdrawal,
                source_file,
                extracted_at
            )
            FROM STDIN
            """
        ) as copy:

            count = 0

            for row in reader:

                copy.write_row(
                    (
                        parse_datetime(row["Dispatch Interval"]),
                        blank_to_none(row["Operational Demand"]),
                        blank_to_none(
                            row["Unscheduled Operational Demand"]
                        ),
                        blank_to_none(row["Operational Withdrawal"]),
                        file_path.name,
                        parse_datetime(row["Extracted At"]),
                    )
                )

                count += 1

    print(f"Loaded {count:,} rows")


# --------------------------------------------------
# Market prices
# --------------------------------------------------

def load_market_prices(conn):

    file_path = RAW_DIR / "MarketClearingPrices-2025.csv"

    print("\nLoading:", file_path.name)

    with open_csv(file_path) as f:

        reader = csv.DictReader(f)

        with conn.cursor().copy(
            """
            COPY staging.market_clearing_price (
                dispatch_interval,
                energy_clearing_price,
                contingency_raise_clearing_price,
                contingency_lower_clearing_price,
                regulation_raise_clearing_price,
                regulation_lower_clearing_price,
                rocof_clearing_price,
                failure_reason,
                source_file,
                extracted_at
            )
            FROM STDIN
            """
        ) as copy:

            count = 0

            for row in reader:

                copy.write_row(
                    (
                        parse_datetime(row["Dispatch Interval"]),
                        blank_to_none(row["Energy Clearing Price"]),
                        blank_to_none(
                            row["Contingency Raise Clearing Price"]
                        ),
                        blank_to_none(
                            row["Contingency Lower Clearing Price"]
                        ),
                        blank_to_none(
                            row["Regulation Raise Clearing Price"]
                        ),
                        blank_to_none(
                            row["Regulation Lower Clearing Price"]
                        ),
                        blank_to_none(row["RoCoF Clearing Price"]),
                        blank_to_none(row["Failure Reason"]),
                        file_path.name,
                        parse_datetime(row["Extracted At"]),
                    )
                )

                count += 1

    print(f"Loaded {count:,} rows")


# --------------------------------------------------
# Facility reference
# --------------------------------------------------

def load_facilities(conn):

    file_path = RAW_DIR / "facilities.csv"

    print("\nLoading:", file_path.name)

    with open_csv(file_path) as f:

        reader = csv.DictReader(f)

        with conn.cursor().copy(
            """
            COPY staging.facility_reference (
                facility_code,
                participant_code,
                participant_name,
                facility_class,
                system_size_mw,
                remaining_embedded_generator_capacity_mw,
                reference_extracted_at
            )
            FROM STDIN
            """
        ) as copy:

            count = 0

            for row in reader:

                copy.write_row(
                    (
                        blank_to_none(row["Facility Code"]),
                        blank_to_none(row["Participant Code"]),
                        blank_to_none(row["Participant Name"]),
                        blank_to_none(row["Facility Class"]),
                        blank_to_none(row["System Size (MW)"]),
                        blank_to_none(
                            row[
                                "Remaining capacity from embedded generator (MW)"
                            ]
                        ),
                        parse_datetime(row["Extracted At"]),
                    )
                )

                count += 1

    print(f"Loaded {count:,} rows")


# --------------------------------------------------
# Facility SCADA
# --------------------------------------------------

def load_scada(conn):

    files = sorted(
        RAW_DIR.glob("FacilityScada-2025-*.csv")
    )

    if len(files) != 12:
        raise ValueError(
            f"Expected 12 SCADA files, found {len(files)}."
        )

    total_count = 0

    with conn.cursor().copy(
        """
        COPY staging.facility_scada (
            dispatch_interval,
            facility_code,
            average_mwh,
            source_file,
            extracted_at
        )
        FROM STDIN
        """
    ) as copy:

        for file_path in files:

            print("\nLoading:", file_path.name)

            file_count = 0

            with open_csv(file_path) as f:

                reader = csv.DictReader(f)

                for row in reader:

                    copy.write_row(
                        (
                            parse_datetime(
                                row["Dispatch Interval"]
                            ),
                            blank_to_none(
                                row["Facility Code"]
                            ),
                            blank_to_none(
                                row["Average MWh"]
                            ),
                            file_path.name,
                            parse_datetime(
                                row["Extracted At"]
                            ),
                        )
                    )

                    file_count += 1
                    total_count += 1

            print(f"Loaded {file_count:,} rows")

    print(
        f"\nTotal SCADA rows loaded: {total_count:,}"
    )


# --------------------------------------------------
# Main
# --------------------------------------------------

connection_string = (
    f"dbname={DB_NAME} "
    f"user={DB_USER} "
    f"password={DB_PASSWORD} "
    f"host={DB_HOST} "
    f"port={DB_PORT}"
)

print("\nConnecting to PostgreSQL...")

with psycopg.connect(connection_string) as conn:

    print("Connected.")

    # Make script safely rerunnable during development
    with conn.cursor() as cur:
        cur.execute(
            """
            TRUNCATE TABLE
                staging.facility_scada,
                staging.facility_reference,
                staging.market_clearing_price,
                staging.operational_demand;
            """
        )

    print("Existing staging data cleared.")

    load_operational_demand(conn)
    load_market_prices(conn)
    load_facilities(conn)
    load_scada(conn)

    conn.commit()

print("\n=== STAGING LOAD COMPLETE ===")
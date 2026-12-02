from pathlib import Path
from urllib.request import urlopen
import shutil


# --------------------------------------------------
# Settings
# --------------------------------------------------

YEAR = 2025

BASE_URL = (
    "https://data.wa.aemo.com.au/"
    "datafiles/facility-scada-csv"
)

RAW_DIR = Path("data/raw")

RAW_DIR.mkdir(parents=True, exist_ok=True)


# --------------------------------------------------
# Download monthly SCADA files
# --------------------------------------------------

print(f"\n=== DOWNLOAD FACILITY SCADA {YEAR} ===")

for month in range(1, 13):

    filename = f"FacilityScada-{YEAR}-{month:02d}.csv"

    url = f"{BASE_URL}/{filename}"

    destination = RAW_DIR / filename
    temporary_file = RAW_DIR / f"{filename}.part"

    # Keep files that have already been downloaded
    if destination.exists():
        print(f"SKIP     {filename} (already exists)")
        continue

    print(f"DOWNLOAD {filename}")

    try:
        with urlopen(url) as response:

            expected_size = response.headers.get("Content-Length")

            with open(temporary_file, "wb") as output:
                shutil.copyfileobj(response, output)

        actual_size = temporary_file.stat().st_size

        # Check download size when the server provides Content-Length
        if expected_size is not None:
            expected_size = int(expected_size)

            if actual_size != expected_size:
                temporary_file.unlink(missing_ok=True)

                raise ValueError(
                    f"Download size mismatch for {filename}: "
                    f"expected {expected_size:,} bytes, "
                    f"received {actual_size:,} bytes."
                )

        # Rename only after a complete download
        temporary_file.replace(destination)

        print(
            f"OK       {filename} "
            f"({actual_size / 1_000_000:.1f} MB)"
        )

    except Exception as error:

        temporary_file.unlink(missing_ok=True)

        print(f"ERROR    {filename}")
        print(error)

        raise


print("\n=== DOWNLOAD COMPLETE ===")

downloaded_files = sorted(
    RAW_DIR.glob(f"FacilityScada-{YEAR}-*.csv")
)

print("Files available:", len(downloaded_files))

for file in downloaded_files:
    print(file.name)
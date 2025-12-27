import requests
import datetime
import argparse

from pathlib import Path

# Argument parsing
def parse_args():
    # CLI options for controlling the rolling window.
    args = argparse.ArgumentParser()
    args.add_argument("--start_date", "-s", type=str, default=None, help="YYYY-MM-DD. Defaults to 30 days ago.")
    args.add_argument("--end_date", type=str, default=None, help="YYYY-MM-DD. Defaults to yesterday.")
    args.add_argument("--dry-run", action="store_true")
    return args.parse_args()

# Date handling
def generate_dates(start_date: str | None, end_date: str | None):
    # Default end date is yesterday to avoid partial current-day data.
    if end_date is None:
        end_dt = datetime.date.today() - datetime.timedelta(days=1)
    else:
        end_dt = datetime.date.fromisoformat(end_date)

    # Default start date is 30 days before today (rolling window).
    if start_date is None:
        start_dt = datetime.date.today() - datetime.timedelta(days=30)
    else:
        start_dt = datetime.date.fromisoformat(start_date)

    return start_dt, end_dt


def setup_date_generator(start_date: datetime.date, end_date: datetime.date):
    # Generate list of all dates between start and end (inclusive).
    n_days = range((end_date - start_date).days + 1)
    return [start_date + datetime.timedelta(days=i) for i in n_days]


# Staging directory setup
def create_directories():
    # Resolve project root (relative to this script)
    PROJECT_DIR = Path(__file__).absolute().parent.parent.parent

    # Define staging root for VR data
    STAGING_ROOT = PROJECT_DIR / "data" / "lake" / "staging" / "vr"

    # Create staging root if it does not exist
    STAGING_ROOT.mkdir(parents=True, exist_ok=True)

    return STAGING_ROOT


# Main
if __name__ == "__main__":
    # Parse CLI arguments
    args = parse_args()

    # Create staging directory
    STAGING_ROOT = create_directories()

    # Parse and generate date range
    start_date, end_date = generate_dates(args.start_date, args.end_date)
    list_of_dates = setup_date_generator(start_date, end_date)

    print(f"[INFO] Fetching VR live-trains data from {start_date} to {end_date}")

    # Base URL for Digitraffic railway API.
    BASE_URL = "https://rata.digitraffic.fi/api/v1"

    # Loop through days and fetch data
    for day in list_of_dates:
        # Build request URL for a specific date.
        url = f"{BASE_URL}/trains/{day.isoformat()}"
        params = {"date": day.isoformat()}

        # Fetch data from API.
        response = requests.get(url)

        # Print error if request failed
        if not response.ok:
            print(f"[ERROR] {day} -> {response.status_code} {response.reason}")

        # Create output folder for the day.
        day_dir = STAGING_ROOT / str(day)
        day_dir.mkdir(parents=True, exist_ok=True)

        # Define output file path.
        output_path = day_dir / "live_trains.json"

        # Dry-run: only print target path.
        if args.dry_run:
            print(f"[SIMULATION] Writing to {output_path}")
        else:
            # Write raw response to file.
            output_path.write_text(response.text)

        print(f"[OK] {day} -> {output_path}")

    # TTL cleanup for rolling-window storage.
    def cleanup_staging(staging_root: Path, days_to_keep: int = 30):
        print(f"[INFO] Running TTL cleanup (keeping last {days_to_keep} days)...")
        cutoff_date = datetime.date.today() - datetime.timedelta(days=days_to_keep)
        
        for item in staging_root.iterdir():
            if item.is_dir():
                try:
                    # Expect directory names to be YYYY-MM-DD.
                    dir_date = datetime.date.fromisoformat(item.name)
                    
                    if dir_date < cutoff_date:
                        if args.dry_run:
                            print(f"[SIMULATION] Would delete {item}")
                        else:
                            print(f"[DELETE] Removing old data: {item}")
                            import shutil
                            shutil.rmtree(item)
                except ValueError:
                    # Skip directories that are not valid dates
                    continue

    cleanup_staging(STAGING_ROOT)

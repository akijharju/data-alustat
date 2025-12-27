import requests
import datetime
import argparse

from itertools import product
from pathlib import Path

def parse_args():
    args = argparse.ArgumentParser()
    args.add_argument("--start_date", "-s", type=str, required=True)
    args.add_argument("--end_date", type=str, default=None)
    args.add_argument("--trucks", "-t", type=int, nargs="+", required=True)
    args.add_argument("--dry-run", action="store_true")
    args = args.parse_args()
    return args

def generate_dates(start_date: str, end_date: str|None) -> tuple[datetime.date, datetime.date]:
    start_dt = datetime.date.fromisoformat(start_date)

    if end_date is None:
        end_dt = datetime.date.today() - datetime.timedelta(days=1)
    else:
        end_dt = datetime.date.fromisoformat(end_date)

    return start_dt, end_dt

def create_directories(trucks: list[int]):
    PROJECT_DIR = Path(__file__).absolute().parent.parent.parent
    STAGING_ROOT = PROJECT_DIR / "data" / "lake" / "staging" / "jaateloauto"
    STAGING_ROOT.mkdir(parents=True, exist_ok=True)

    for truck in trucks:
        TRUCK_DIR = STAGING_ROOT / str(truck)
        TRUCK_DIR.mkdir(parents=True, exist_ok=True)

    return STAGING_ROOT

def setup_date_truck_generator(trucks: list[int], start_date: datetime.date, end_date: datetime.date):
    n_days_gen = range((end_date - start_date).days + 1)
    list_of_dates = [start_date + datetime.timedelta(days=i) for i in n_days_gen]
    return product(list_of_dates, trucks)

if __name__ == "__main__":
    args = parse_args()
    STAGING_ROOT = create_directories(args.trucks)
    start_date, end_date = generate_dates(args.start_date, args.end_date)
    date_trucks = setup_date_truck_generator(args.trucks, start_date, end_date)

    print(f"[INFO] Fetching data from {start_date} to {end_date} for trucks {args.trucks}")

    host = "http://localhost:8001"

    for day, truck in date_trucks:

        r = requests.get(f"{host}/truck/{day}/{truck}")
        if r.ok:
            r.json()
        else:
            print(f"[ERROR] {r.status_code} {r.reason}")

        output_path = STAGING_ROOT / str(truck) / f"{day}.json"

        if args.dry_run:
            print(f"[SIMULATION] Writing to {output_path}")
        else:
            output_path.write_text(r.text)

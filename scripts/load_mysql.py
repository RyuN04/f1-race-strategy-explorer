import pandas as pd
from pathlib import Path
from db_connection import engine

PROJECT_ROOT = Path(__file__).resolve().parent.parent
PROCESSED_DIR = PROJECT_ROOT / "data" / "processed"

tables = [
    ("Meetings", "meetings.csv"),
    ("Sessions", "sessions.csv"),
    ("Session_Drivers", "session_drivers.csv"),
    ("Laps", "laps.csv"),
    ("Stints", "stints.csv"),
    ("Pit_stops", "pit_stops.csv"),
    ("Position_updates", "position_updates.csv"),
    ("Car_data", "car_data.csv")
]

# check data is loaded into the final project database.
assert engine.url.database == "f1_strategy"

with engine.begin() as connection:
    for table, filename in tables:
        df = pd.read_csv(PROCESSED_DIR / filename)

        df.to_sql(
            table,
            connection,
            if_exists="append",
            index=False,
            chunksize=1000
        )

        print(f"Loaded {table}: {len(df)} rows")


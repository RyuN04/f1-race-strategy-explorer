import json
from pathlib import Path

import pandas as pd

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = PROJECT_ROOT / "data" / "raw"
PROCESSED_DIR = PROJECT_ROOT / "data" / "processed"

PROCESSED_DIR.mkdir(parents=True, exist_ok=True)


def load_json(filename):
    """Read a raw JSON file into a DataFrame."""
    with open(RAW_DIR / filename, "r") as file:
        return pd.DataFrame(json.load(file))


def save_csv(df, filename):
    """Save cleaned data for loading into MySQL."""
    df.to_csv(PROCESSED_DIR / filename, index=False)
    print(f"Saved {filename}: {len(df)} rows")


def clean_datetime(df, columns):
    """Convert OpenF1 timestamps to UTC MySQL DATETIME format."""
    for column in columns:
        df[column] = pd.to_datetime(
            df[column], utc=True, errors="coerce"
        ).dt.strftime("%Y-%m-%d %H:%M:%S.%f")
    return df


def main():
    meeting_key = 1232
    session_key = 9496

    # 1. Meetings
    meetings = load_json(f"meetings_{meeting_key}.json")
    meetings = meetings[
        [
            "meeting_key", "meeting_name", "year",
            "circuit_key", "circuit_short_name",
            "country_name", "date_start"
        ]
    ]
    meetings = clean_datetime(meetings, ["date_start"])
    save_csv(meetings, "meetings.csv")

    # 2. Sessions
    sessions = load_json(f"sessions_{session_key}.json")
    sessions = sessions[
        [
            "session_key", "meeting_key", "session_name",
            "session_type", "date_start", "date_end"
        ]
    ]
    sessions = clean_datetime(sessions, ["date_start", "date_end"])
    save_csv(sessions, "sessions.csv")

    # 3. Session drivers
    drivers = load_json(f"drivers_{session_key}.json")
    drivers = drivers[
        [
            "session_key", "driver_number",
            "full_name", "name_acronym", "team_name"
        ]
    ]
    save_csv(drivers, "session_drivers.csv")

    # 4. Laps
    laps = load_json(f"laps_{session_key}.json")
    laps = laps[
        [
            "session_key", "driver_number", "lap_number",
            "date_start", "lap_duration",
            "duration_sector_1", "duration_sector_2",
            "duration_sector_3", "is_pit_out_lap"
        ]
    ]

    laps = laps.rename(columns={
        "date_start": "lap_start_time",
        "duration_sector_1": "sector_1",
        "duration_sector_2": "sector_2",
        "duration_sector_3": "sector_3"
    })

    laps = clean_datetime(laps, ["lap_start_time"])
    laps["is_pit_out_lap"] = laps["is_pit_out_lap"].astype(int)
    save_csv(laps, "laps.csv")

    # 5. Stints
    stints = load_json(f"stints_{session_key}.json")
    stints = stints[
        [
            "session_key", "driver_number", "stint_number",
            "compound", "lap_start", "lap_end",
            "tyre_age_at_start"
        ]
    ]
    save_csv(stints, "stints.csv")

    # 6. Pit stops
    pits = load_json(f"pit_{session_key}.json")
    pits = pits[
        [
            "session_key", "driver_number", "lap_number",
            "date", "lane_duration", "stop_duration"
        ]
    ]
    pits = pits.rename(columns={"date": "event_time"})
    pits = clean_datetime(pits, ["event_time"])
    save_csv(pits, "pit_stops.csv")

    # 7. Position updates
    positions = load_json(f"position_{session_key}.json")
    positions = positions[
        ["session_key", "driver_number", "date", "position"]
    ]
    positions = positions.rename(columns={"date": "observed_at"})
    positions = clean_datetime(positions, ["observed_at"])
    save_csv(positions, "position_updates.csv")

    # 8. Car data
    car_files = sorted(RAW_DIR.glob(f"car_data_{session_key}_*.json"))

    car_frames = []
    for filepath in car_files:
        with open(filepath, "r") as file:
            car_frames.append(pd.DataFrame(json.load(file)))

    cars = pd.concat(car_frames, ignore_index=True)
    cars = cars[
        [
            "session_key", "driver_number", "date",
            "speed", "throttle", "brake", "rpm", "n_gear"
        ]
    ]
    cars = cars.rename(columns={"date": "observed_at"})
    cars = clean_datetime(cars, ["observed_at"])
    save_csv(cars, "car_data.csv")

    print("\nData cleaning complete!")


if __name__ == "__main__":
    main()


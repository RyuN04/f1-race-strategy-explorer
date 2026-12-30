
import requests
import json
import time
from pathlib import Path


# API config
BASE_URL = "https://api.openf1.org/v1"

# find project folder automatically
PROJECT_ROOT = Path(__file__).resolve().parent.parent

# Folder where raw data will be saved
RAW_DIR = PROJECT_ROOT / "data" / "raw"

RAW_DIR.mkdir(parents=True, exist_ok=True)


def fetch_data(endpoint, params, filename):
    """
    Download data from OpenF1 and save it
    as a JSON file.
    """

    filepath = RAW_DIR / filename

    # Reuse data if it has already been downloaded
    if filepath.exists():

        print(f"Already downloaded: {filename}")

        with open(filepath, "r") as file:
            return json.load(file)

    # Construct API URL
    url = f"{BASE_URL}/{endpoint}"

    print(f"\nDownloading {endpoint}...")

    # API request
    response = requests.get(
        url,
        params=params,
        timeout=90
    )

    response.raise_for_status()

    # convert response to python data
    data = response.json()

    # Make sure api returned records
    if not isinstance(data, list) or not data:
        raise ValueError(
            f"No records returned for {endpoint}"
        )

    #save raw data to JSON
    with open(filepath, "w") as file:
        json.dump(data, file, indent=2)

    print(f"Records downloaded: {len(data):,}")
    print(f"Saved to: {filename}")

    time.sleep(2.2)

    return data


def main():

    # Pilot race: 2024 Japanese Grand Prix
    meeting_key = 1232
    session_key = 9496

    print("--- STARTING DATA ACQUISITION ---")

    # Meetings
    fetch_data(
        "meetings",
        {"meeting_key": meeting_key},
        f"meetings_{meeting_key}.json"
    )

    # Sessions
    fetch_data(
        "sessions",
        {"session_key": session_key},
        f"sessions_{session_key}.json"
    )

    # Drivers
    fetch_data(
        "drivers",
        {"session_key": session_key},
        f"drivers_{session_key}.json"
    )

    # Laps
    fetch_data(
        "laps",
        {"session_key": session_key},
        f"laps_{session_key}.json"
    )

    # Tire stints
    fetch_data(
        "stints",
        {"session_key": session_key},
        f"stints_{session_key}.json"
    )

    # Pit stops
    fetch_data(
        "pit",
        {"session_key": session_key},
        f"pit_{session_key}.json"
    )

    # Position updates
    fetch_data(
        "position",
        {"session_key": session_key},
        f"position_{session_key}.json"
    )

    # Car data for selected drivers
    selected_drivers = [1, 11]

    for driver_number in selected_drivers:

        fetch_data(
            "car_data",
            {
                "session_key": session_key,
                "driver_number": driver_number
            },
            f"car_data_{session_key}_{driver_number}.json"
        )

    print("\n--- DATA ACQUISITION COMPLETE ---")


if __name__ == "__main__":
    main()

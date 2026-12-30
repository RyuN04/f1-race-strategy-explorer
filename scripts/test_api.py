
import requests
import pandas as pd

# Get meeting info
url = "https://api.openf1.org/v1/meetings"

params = {
    "year": 2024,
    "country_name": "Japan"
}

response = requests.get(url, params=params, timeout=60)
response.raise_for_status()

data = response.json()
df = pd.DataFrame(data)

print("\n--- MEETING INFORMATION ---")

print(df[[
    "meeting_key",
    "meeting_name",
    "country_name",
    "year"
]].to_string(index=False))

# Get the meeting key
meeting_key = data[0]["meeting_key"]

print("\nMeeting key:", meeting_key)


# get sessions for this meeting
session_url = "https://api.openf1.org/v1/sessions"

session_params = {
    "meeting_key": meeting_key
}

response = requests.get(
    session_url,
    params=session_params,
    timeout=60
)

response.raise_for_status()

sessions = response.json()
session_df = pd.DataFrame(sessions)

print("\n--- ALL SESSIONS ---")

print(session_df[[
    "session_key",
    "session_name",
    "session_type",
    "date_start"
]].to_string(index=False))


race_df = session_df[
    session_df["session_name"] == "Race"
]

session_key = race_df.iloc[0]["session_key"]

print("\n--- RACE SESSION ---")
print("Race session key:", session_key)

import streamlit as st
import pandas as pd
import sys
import re
from pathlib import Path
from datetime import timedelta
from sqlalchemy import text

PROJECT_ROOT = Path(__file__).resolve().parent.parent
sys.path.append(str(PROJECT_ROOT / "scripts"))
from db_connection import engine

st.set_page_config(page_title="F1 Strategy Explorer", layout="wide")

#execute  SQL using the existing connection.
def run_query(query, params=None):
    return pd.read_sql(text(query), engine, params=params or {})

# read existing workload 
sql_content = (PROJECT_ROOT / "sql" / "queries.sql").read_text()
sql_content = "\n".join(line for line in sql_content.splitlines()
                        if not line.strip().startswith("--"))
queries = [q.strip() for q in sql_content.split(";")
           if q.strip().upper().startswith("SELECT")]

options = [
    "Q1: Average Lap-Time Performance",
    "Q2: Tire Degradation",
    "Q3A: Detailed Tire Strategy",
    "Q3B: Tire Strategy Summary",
    "Q4A: Pit Lane Performance",
    "Q4B: Position Changes",
    "Q5: Teammate Consistency",
    "Q6A: Telemetry Metrics",
    "Q6B: Gear Usage",
    "Q6C: Time-Range Telemetry"
]
descriptions = [
    "Compare average valid lap times across drivers. Lower times indicate faster race pace.",
    "Compare lap times across tire compounds as stints progress. Fuel load, traffic and changing sample sizes also affect lap times.",
    "Explore the tire compounds and lap ranges used by each driver.",
    "Compare recorded stint counts, compounds used and average stint lengths.",
    "Compare time spent in the pit lane, not just stationary service time. Abnormal lane durations are excluded.",
    "Track a driver's recorded race position changes. Position 1 is the lead.",
    "Compare lap-time consistency within teams. Lower standard deviation indicates greater consistency; sample sizes may differ.",
    "Compare speed, throttle, RPM and braking across drivers with available telemetry.",
    "Compare the proportion of valid telemetry observations recorded in each gear.",
    "Inspect speed, throttle, braking, RPM and gear within a selected time window."
]

st.title("F1 Race Strategy and Performance Explorer")
st.write("Explore Formula 1 race strategy and driver performance.")
if len(queries) != len(options):
    st.error("Expected ten SELECT queries in queries.sql. Check the finalized workload.")
    st.stop()

# Race options from db
races = run_query("""
    SELECT m.year, m.meeting_name, s.session_key
    FROM Meetings m JOIN Sessions s ON m.meeting_key = s.meeting_key
    WHERE s.session_name = 'Race' OR s.session_type = 'Race'
    ORDER BY m.year, m.meeting_name
""")
if races.empty:
    st.warning("No race sessions are available in the database.")
    st.stop()

st.sidebar.header("Race Selection")
year = st.sidebar.selectbox("Season", sorted(races.year.unique(), reverse=True))
season = races[races.year == year]
race_names = dict(zip(season.session_key, season.meeting_name))
session_key = int(st.sidebar.selectbox("Grand Prix", list(race_names),
                                      format_func=lambda k: race_names[k]))
st.caption(f"{year} {race_names[session_key]} | Race")
st.sidebar.header("Analysis Selection")
analysis = st.sidebar.selectbox("Select an analysis", options)
i = options.index(analysis)
st.subheader(analysis)
st.write(descriptions[i])

#replace example parameter values in the finalized SQL.
query = re.sub(r"(\bsession_key\s*=\s*)9496\b", r"\g<1>:session_key", queries[i])
params = {"session_key": session_key}

#select drivers w/required data.
if i in (5, 9):
    table = "Position_updates" if i == 5 else "Car_data"
    drivers = run_query(f"""
        SELECT DISTINCT d.driver_number, d.full_name
        FROM Session_Drivers d JOIN {table} t
          ON d.session_key = t.session_key AND d.driver_number = t.driver_number
        WHERE d.session_key = :session_key
        ORDER BY d.full_name
    """, params)
    if drivers.empty:
        st.info("No data is available for this analysis in the selected race.")
        st.stop()
    names = dict(zip(drivers.driver_number, drivers.full_name))
    driver = st.sidebar.selectbox("Driver", list(names),
                                  format_func=lambda k: names[k],
                                  index=list(names).index(1) if 1 in names else 0)
    params["driver_number"] = int(driver)
    query = re.sub(r"(\bdriver_number\s*=\s*)1\b", r"\g<1>:driver_number", query)

if i == 9:
    bounds = run_query("""
        SELECT MIN(observed_at) AS first_time, MAX(observed_at) AS last_time
        FROM Car_data WHERE session_key = :session_key AND driver_number = :driver_number
    """, params)
    first = pd.Timestamp(bounds.iloc[0].first_time)
    last = pd.Timestamp(bounds.iloc[0].last_time)
    if pd.isna(first) or pd.isna(last):
        st.info("No timestamped telemetry available.")
        st.stop()
    first = first.floor("min").to_pydatetime()
    last = last.to_pydatetime()
    max_offset = max(0, int((last - first).total_seconds() // 60))
    default_offset = 0
    if session_key == 9496:
        default_offset = max(0, min(max_offset, int((pd.Timestamp('2024-04-07 06:00:00').to_pydatetime() - first).total_seconds() // 60)))
    offset = st.sidebar.number_input("Start (minutes from first recorded minute)", 0, max_offset, default_offset, step=1, key=f"offset_{session_key}_{driver}")
    duration = st.sidebar.number_input("Window length (minutes)", 1, 30, 5, step=1)
    start = first + timedelta(minutes=int(offset))
    end = start + timedelta(minutes=int(duration))
    params.update(start_time=start, end_time=end)
    query = re.sub(r"(observed_at\s*>=\s*)'[^']+'", r"\g<1>:start_time", query)
    query = re.sub(r"(observed_at\s*<\s*)'[^']+'", r"\g<1>:end_time", query)
    st.caption(f"Selected window (UTC): {start} to {end}")

with st.spinner("Retrieving race data..."):
    df = run_query(query, params)

# dipslay filters operate on the SQL results: race, driver and time
if "team_name" in df.columns and not df.empty:
    teams = sorted(df.team_name.dropna().unique())
    team = st.sidebar.selectbox("Team", ["All teams"] + teams)
    if team != "All teams":
        df = df[df.team_name == team]
if i == 2 and not df.empty:
    driver_name = st.sidebar.selectbox("Driver", ["All drivers"] + sorted(df.full_name.dropna().unique()))
    if driver_name != "All drivers":
        df = df[df.full_name == driver_name]
if i == 1 and not df.empty:
    compounds = sorted(df.compound.dropna().unique())
    selected = st.sidebar.multiselect("Tire compounds", compounds, default=compounds)
    df = df[df.compound.isin(selected)]

if df.empty:
    st.info("No records match the current selection.")
else:
    if i == 0:
        st.bar_chart(df, x="full_name", y="avg_lap_time", x_label="Driver", y_label="Average lap time (s)")
    elif i == 1:
        st.line_chart(df, x="lap_in_stint", y="avg_lap_time", color="compound", x_label="Lap in stint", y_label="Average lap time (s)")
        st.caption("Later stint laps may have fewer observations; see lap_count below.")
    elif i == 2:
        st.bar_chart(df, x="full_name", y="stint_length", color="compound", stack=True, y_label="Recorded stint laps")
        st.caption("Bars show total recorded laps by compound; the table shows actual stint order.")
    elif i == 3:
        st.bar_chart(df, x="full_name", y="total_stints", y_label="Recorded stints")
    elif i == 4:
        st.bar_chart(df, x="full_name", y="avg_pit_lane_duration", y_label="Average pit lane duration (s)")
    elif i == 5:
        st.scatter_chart(df, x="observed_at", y="position", y_label="Race position (1 = lead)")
        st.caption("Each point is a recorded position update, not a continuous measurement.")
    elif i == 6:
        st.bar_chart(df, x="full_name", y="lap_time_stddev", color="team_name", y_label="Lap-time standard deviation (s)")
    elif i == 7:
        st.bar_chart(df, x="full_name", y=["avg_speed", "max_speed"], stack=False, y_label="Speed (km/h)")
        st.bar_chart(df, x="full_name", y=["full_throttle_pct", "braking_pct"], stack=False, y_label="Share of observations (%)")
    elif i == 8:
        df = df.copy()
        df["gear_pct"] = 100 * df.telemetry_records / df.groupby("full_name").telemetry_records.transform("sum")
        st.bar_chart(df, x="gear", y="gear_pct", color="full_name", stack=False, y_label="Share of gear observations (%)")
    elif i == 9:
        st.line_chart(df, x="observed_at", y="speed", y_label="Speed (km/h)")
        st.line_chart(df, x="observed_at", y=["throttle", "brake"], y_label="Throttle / brake (%)")
        st.line_chart(df, x="observed_at", y="rpm", y_label="RPM")
        st.line_chart(df, x="observed_at", y="n_gear", y_label="Gear")

st.subheader("Detailed Results")
st.dataframe(df, hide_index=True)
st.caption(f"Rows displayed: {len(df)}")


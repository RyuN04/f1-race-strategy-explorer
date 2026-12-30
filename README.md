# F1 Race Strategy and Performance Explorer

An end-to-end Formula 1 analytics project built with Python, MySQL, and Streamlit. The platform integrates race, driver, lap, tire strategy, pit-stop, position, and telemetry data from the OpenF1 API into a relational database, with an interactive dashboard for exploring race performance.

Developed as an individual graduate course project for **DSCI 551: Foundations of Data Management** at the University of Southern California (Fall 2026).

## Project highlights

| Metric | Result |
| --- | ---: |
| Relational database tables | 8 |
| Telemetry observations | 82,156 |
| Analytical SQL queries | 10 |
| Telemetry query runtime reduction | 85.64% |
| Lap-time query runtime reduction | 72.65%–79.40% |

The project goes beyond data visualization by evaluating how database indexing and query rewriting improve analytical query performance without changing the results.

## Technology stack

- **Python:** pandas, requests, SQLAlchemy, PyMySQL, python-dotenv
- **Database:** MySQL, SQL, composite indexes, query optimization
- **Data source:** [OpenF1 API](https://openf1.org/)
- **Dashboard:** Streamlit
- **Performance analysis:** MySQL `EXPLAIN` and `EXPLAIN ANALYZE`

## Architecture and data pipeline

```mermaid
flowchart LR
    A[OpenF1 REST API] --> B[Raw JSON files]
    B --> C[Python and pandas: cleaning and transformation]
    C --> D[Processed CSV files]
    D --> E[MySQL relational database]
    E --> F[Analytical SQL queries]
    F --> G[Streamlit dashboard]
```

1. **Extract:** Retrieve race data through the OpenF1 REST API and cache responses as JSON.
2. **Transform:** Select and rename attributes, standardize timestamps to UTC, and convert raw records into structured CSV files.
3. **Load:** Populate the MySQL tables in dependency order using pandas and SQLAlchemy.
4. **Analyze:** Execute the SQL workload against the database and return the results to the dashboard.
5. **Optimize:** Compare query execution plans and runtimes using secondary indexes and query rewriting.

## Database design and dataset

The pilot dataset covers the **2024 Japanese Grand Prix** (OpenF1 meeting key `1232`, race session key `9496`). Race-level data includes 20 drivers; high-frequency telemetry is available for two selected drivers, Max Verstappen and Sergio Pérez.

The schema supports multiple meetings and sessions, although the included acquisition and cleaning scripts are configured for this pilot race.

```mermaid
erDiagram
    Meetings ||--o{ Sessions : contains
    Sessions ||--o{ Session_Drivers : includes
    Session_Drivers ||--o{ Laps : records
    Session_Drivers ||--o{ Stints : uses
    Session_Drivers ||--o{ Pit_stops : makes
    Session_Drivers ||--o{ Position_updates : receives
    Session_Drivers ||--o{ Car_data : generates
```

| Table | Description | Rows in pilot dataset |
| --- | --- | ---: |
| `Meetings` | Grand Prix and circuit metadata | 1 |
| `Sessions` | Race session information | 1 |
| `Session_Drivers` | Drivers and teams participating in a session | 20 |
| `Laps` | Lap times, sector times, and pit-out indicators | 908 |
| `Stints` | Tire compounds, stint boundaries, and tire age | 74 |
| `Pit_stops` | Pit-stop events, lane durations, and stop durations | 54 |
| `Position_updates` | Timestamped changes in race position | 443 |
| `Car_data` | Timestamped speed, throttle, brake, RPM, and gear | 82,156 |
| **Total** | | **83,657** |

Primary and foreign keys enforce the relationships between meetings, sessions, drivers, and their corresponding race records. The composite key `(session_key, driver_number)` identifies a driver within a specific session, while telemetry and event tables use surrogate primary keys.

The full schema is available in [sql/schema.sql](sql/schema.sql).

## Analytical workload and dashboard

The Streamlit application provides interactive charts and detailed query results for ten analytical use cases. Users can select a season, race, and analysis, with additional filters for drivers, teams, tire compounds, or telemetry time windows where applicable.

| Query | Analysis |
| --- | --- |
| Q1 | Compare average valid lap times across drivers |
| Q2 | Analyze lap-time changes across tire stints and compounds |
| Q3A | Examine detailed tire strategies and stint lengths |
| Q3B | Summarize drivers' tire strategies |
| Q4A | Compare pit lane performance |
| Q4B | Track a selected driver's recorded race position updates |
| Q5 | Compare teammate lap-time consistency using standard deviation |
| Q6A | Compare available telemetry metrics, including speed, throttle, braking, and RPM |
| Q6B | Analyze gear usage |
| Q6C | Explore telemetry over a selected driver-specific time window |

The dashboard reads the SQL workload from [sql/queries.sql](sql/queries.sql) and binds selected parameters when executing queries. It also presents the underlying result tables for inspection.

### Analytical considerations

- Lap-time comparisons exclude nonpositive and missing lap times, identified pit-out laps, and laps more than 20% slower than the driver's minimum eligible lap time. Tire-stint comparisons are limited to soft, medium, and hard compounds.
- Tire-stint lap-time trends are an indirect indicator of tire performance, not an isolated measurement of degradation. Fuel load, traffic, and varying sample sizes can affect the results.
- Pit lane performance measures the time spent in the pit lane, not solely the stationary pit stop.
- Position data consists of recorded updates rather than continuous position measurements.
- Telemetry analyses only compare drivers with available telemetry.

## Query performance optimization

Three experiments evaluated alternative physical designs and query implementations. Execution time was measured using `EXPLAIN ANALYZE`, with five runs per configuration. Reported times are means from the original project benchmarks and may vary across hardware, database versions, and caching conditions.

### Experiment 1: Composite indexing

A composite index on the telemetry table was created to optimize queries filtering by session, driver, and timestamp:

```sql
CREATE INDEX idx_car_session_driver_time
ON Car_data (session_key, driver_number, observed_at);
```

| Metric | Before | After |
| --- | ---: | ---: |
| Mean execution time | 85.040 ms | 12.208 ms |
| Rows retrieved by index access | 41,078 | 1,132 |
| Rows in final result | 1,132 | 1,132 |
| Estimated query cost | 721 | 510 |

The composite index reduced mean runtime by **85.64% (6.97× speedup)** and rows retrieved by index access by **97.24%**. MySQL switched from a reference lookup followed by filtering and sorting to a targeted index range scan without an additional filesort.

### Experiment 2: Secondary index on lap data

A composite index on `Laps (session_key, driver_number, lap_duration)` was tested against the original lap-time queries.

| Query | Baseline | With secondary index |
| --- | ---: | ---: |
| Q1 | 44.56 ms | 48.70 ms |
| Q2 | 52.44 ms | 56.34 ms |
| Q5 | 53.20 ms | 48.84 ms |

MySQL continued to choose the existing primary indexes. The additional index did not consistently improve performance, so it was not retained in the final physical design.

### Experiment 3: SQL query rewriting

The original lap-time queries used correlated subqueries to calculate minimum eligible lap duration for each driver. Rewriting the queries to aggregate minimum lap durations once per driver and join the resulting derived table removed repeated subquery execution.

| Query | Baseline mean | Rewritten mean | Runtime reduction | Speedup |
| --- | ---: | ---: | ---: | ---: |
| Q1: Average lap time | 44.560 ms | 9.178 ms | 79.40% | 4.86× |
| Q2: Tire-stint lap times | 52.440 ms | 14.340 ms | 72.65% | 3.66× |
| Q5: Teammate consistency | 53.200 ms | 14.316 ms | 73.09% | 3.72× |

The rewritten queries returned the same analytical results as their original versions. The final implementation therefore retains the original primary indexes for lap data, incorporates the grouped-subquery rewrites, and adds the composite telemetry index.

All benchmark SQL and recorded measurements are available in [experiments/](experiments/). The final index is defined in [sql/indexes.sql](sql/indexes.sql).

## Repository structure

```text
f1-race-strategy-explorer/
├── app/
│   └── app.py
├── scripts/
│   ├── fetch_data.py
│   ├── clean_data.py
│   ├── load_mysql.py
│   ├── db_connection.py
│   ├── inspect_data.py
│   └── test_api.py
├── sql/
│   ├── schema.sql
│   ├── indexes.sql
│   └── queries.sql
├── experiments/
│   ├── experiment1.sql
│   ├── experiment2.sql
│   └── experiment3.sql
├── .env.example
├── .gitignore
├── requirements.txt
└── README.md
```

The `data/raw/` and `data/processed/` directories are created locally by the acquisition and preprocessing scripts.

## Installation and usage

### Prerequisites

- Python 3 with support for the dependencies pinned in `requirements.txt`
- MySQL Server with `EXPLAIN ANALYZE` support (for the performance experiments)
- Access to the OpenF1 API to retrieve the pilot dataset

Run the following commands from the root of the cloned repository. The virtual environment commands shown are for macOS or Linux.

### 1. Install dependencies

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
```

### 2. Configure database credentials

Copy the provided example environment file:

```bash
cp .env.example .env
```

Update the credentials in the local `.env` file using your MySQL account:

```env
DB_HOST=localhost
DB_PORT=3306
DB_USER=your_mysql_username
DB_PASSWORD=your_mysql_password
```

Keep your actual `.env` file private. The connection script uses the database name `f1_strategy`.

### 3. Create the MySQL database and tables

Start your MySQL server. In the following commands, replace `YOUR_MYSQL_USER` with your actual local MySQL username. Enter your password when prompted.

```bash
mysql -u YOUR_MYSQL_USER -p -e "CREATE DATABASE IF NOT EXISTS f1_strategy;"
mysql -u YOUR_MYSQL_USER -p < sql/schema.sql
```

If using a nondefault host or port, add the appropriate `-h` and `-P` arguments.

### 4. Retrieve, clean, and load the data

```bash
python scripts/fetch_data.py
python scripts/clean_data.py
python scripts/load_mysql.py
```

The loader appends records to the existing tables. Run it against a newly initialized, empty project database; rerunning it on an already populated database can cause duplicate records or primary-key conflicts.

### 5. Apply the final index

```bash
mysql -u YOUR_MYSQL_USER -p < sql/indexes.sql
```

Apply the final index once. To reproduce Experiment 1, start from the original schema without the additional telemetry index, then follow the baseline and indexing steps in the experiment file. Do not run index-creation experiments against the final indexed database without first preparing the intended benchmark state.

### 6. Launch the dashboard

```bash
streamlit run app/app.py
```

Open the local URL displayed by Streamlit to interact with the dashboard.

## Data source and limitations

The source data is retrieved from the [OpenF1 REST API](https://api.openf1.org/v1). Raw and processed data are regenerated locally rather than redistributed in this repository. API availability, access requirements, and historical datasets may change.

The current dataset is limited to one race, with telemetry for two drivers. Future extensions could include additional Grand Prix sessions, all available drivers, multi-race comparisons, automated ingestion, and broader performance benchmarking.

This is an independent academic project and is not affiliated with Formula 1, its teams, or OpenF1.

## Author

**Ryuichi Niwa**  
University of Southern California  
DSCI 551: Foundations of Data Management | Fall 2026

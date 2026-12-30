USE f1_strategy;

-- Table 1: Meetings

CREATE TABLE IF NOT EXISTS Meetings (
    meeting_key INT PRIMARY KEY,
    meeting_name VARCHAR(150),
    year INT,
    circuit_key INT,
    circuit_short_name VARCHAR(100),
    country_name VARCHAR(100),
    date_start DATETIME(6)
);

-- Table 2: Sessions

CREATE TABLE IF NOT EXISTS Sessions (
    session_key INT PRIMARY KEY,
    meeting_key INT NOT NULL,
    session_name VARCHAR(100),
    session_type VARCHAR(50),
    date_start DATETIME(6),
    date_end DATETIME(6),

    CONSTRAINT fk_sessions_meetings
        FOREIGN KEY (meeting_key)
        REFERENCES Meetings(meeting_key)
);

-- Table 3: driver data
CREATE TABLE IF NOT EXISTS Session_Drivers (
    session_key INT NOT NULL,
    driver_number INT NOT NULL,
    full_name VARCHAR(100),
    name_acronym VARCHAR(10),
    team_name VARCHAR(100),

    PRIMARY KEY (session_key, driver_number),

    CONSTRAINT fk_drivers_sessions
        FOREIGN KEY (session_key)
        REFERENCES Sessions(session_key)
);

-- Table 4: lap time information
CREATE TABLE IF NOT EXISTS Laps (
    session_key INT NOT NULL,
    driver_number INT NOT NULL,
    lap_number INT NOT NULL,
    lap_start_time DATETIME(6),
    lap_duration DECIMAL(10,3),
    sector_1 DECIMAL(10,3),
    sector_2 DECIMAL(10,3),
    sector_3 DECIMAL(10,3),
    is_pit_out_lap BOOLEAN,

    PRIMARY KEY (session_key, driver_number, lap_number),

    CONSTRAINT fk_laps_drivers
        FOREIGN KEY (session_key, driver_number)
        REFERENCES Session_Drivers(session_key, driver_number)
);

-- Table 5: tire stints
CREATE TABLE IF NOT EXISTS Stints (
    session_key INT NOT NULL,
    driver_number INT NOT NULL,
    stint_number INT NOT NULL,
    compound VARCHAR(20),
    lap_start INT,
    lap_end INT,
    tyre_age_at_start INT,

    PRIMARY KEY (session_key, driver_number, stint_number),

    CONSTRAINT fk_stints_drivers
        FOREIGN KEY (session_key, driver_number)
        REFERENCES Session_Drivers(session_key, driver_number)
);

-- Table 6: pit stop events
CREATE TABLE IF NOT EXISTS Pit_stops (
    pit_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    session_key INT NOT NULL,
    driver_number INT NOT NULL,
    lap_number INT,
    event_time DATETIME(6),
    lane_duration DECIMAL(10,3),
    stop_duration DECIMAL(10,3),

    CONSTRAINT fk_pit_drivers
        FOREIGN KEY (session_key, driver_number)
        REFERENCES Session_Drivers(session_key, driver_number)
);

-- Table 7: drver position updates
CREATE TABLE IF NOT EXISTS Position_updates (
    position_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    session_key INT NOT NULL,
    driver_number INT NOT NULL,
    observed_at DATETIME(6),
    position INT,

    CONSTRAINT fk_position_drivers
        FOREIGN KEY (session_key, driver_number)
        REFERENCES Session_Drivers(session_key, driver_number)
);

-- Table 8: car telemetry data
CREATE TABLE IF NOT EXISTS Car_data (
    data_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    session_key INT NOT NULL,
    driver_number INT NOT NULL,
    observed_at DATETIME(6),
    speed INT,
    throttle INT,
    brake INT,
    rpm INT,
    n_gear INT,

    CONSTRAINT fk_car_drivers
        FOREIGN KEY (session_key, driver_number)
        REFERENCES Session_Drivers(session_key, driver_number)
);
USE f1_strategy;

-- Final physical design

CREATE INDEX idx_car_session_driver_time
ON Car_data (
    session_key,
    driver_number,
    observed_at
);


SHOW INDEX FROM Meetings;

SHOW INDEX FROM Sessions;

SHOW INDEX FROM Session_Drivers;

SHOW INDEX FROM Laps;

SHOW INDEX FROM Stints;

SHOW INDEX FROM Pit_stops;

SHOW INDEX FROM Position_updates;

SHOW INDEX FROM Car_data;


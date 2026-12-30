USE f1_strategy;


-- Q1: Average lap-time performance by driver
-- Which drivers have the fastest average valid race laps?

SELECT
    d.full_name,
    d.team_name,
    ROUND(AVG(l.lap_duration), 3) AS avg_lap_time,
    COUNT(*) AS valid_laps
FROM Laps l
JOIN Session_Drivers d
    ON l.session_key = d.session_key
    AND l.driver_number = d.driver_number
JOIN (
    SELECT
        session_key,
        driver_number,
        MIN(lap_duration) AS min_lap_duration
    FROM Laps
    WHERE session_key = 9496
        AND lap_duration > 0
        AND (is_pit_out_lap = 0
            OR is_pit_out_lap IS NULL)
    GROUP BY session_key, driver_number
) m
    ON l.session_key = m.session_key
    AND l.driver_number = m.driver_number
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0
        OR l.is_pit_out_lap IS NULL)
    AND l.lap_duration <= 1.20 * m.min_lap_duration
GROUP BY
    d.session_key,
    d.driver_number,
    d.full_name,
    d.team_name
ORDER BY avg_lap_time;


-- Q2: Lap-time performance across tire stints
-- How does average lap time change throughout a tire stint for different tire compounds?

SELECT
    s.compound,
    (l.lap_number - s.lap_start + 1) AS lap_in_stint,
    COUNT(*) AS lap_count,
    ROUND(AVG(l.lap_duration), 3) AS avg_lap_time
FROM Laps l
JOIN Stints s
    ON l.session_key = s.session_key
    AND l.driver_number = s.driver_number
    AND l.lap_number BETWEEN s.lap_start AND s.lap_end
JOIN (
    SELECT
        session_key,
        driver_number,
        MIN(lap_duration) AS min_lap_duration
    FROM Laps
    WHERE lap_duration IS NOT NULL
        AND lap_duration > 0
        AND (is_pit_out_lap = 0
            OR is_pit_out_lap IS NULL)
    GROUP BY session_key, driver_number
) m
    ON l.session_key = m.session_key
    AND l.driver_number = m.driver_number
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0
        OR l.is_pit_out_lap IS NULL)
    AND l.lap_duration <= 1.20 * m.min_lap_duration
    AND s.compound IN ('SOFT', 'MEDIUM', 'HARD')
GROUP BY
    s.compound,
    lap_in_stint
ORDER BY
    s.compound,
    lap_in_stint;


-- Q3: Compare tire strategies between drivers

-- Q3A: Detailed tire strategy by driver

SELECT
    d.full_name,
    d.team_name,
    s.stint_number,
    s.compound,
    s.lap_start,
    s.lap_end,
    (s.lap_end - s.lap_start + 1) AS stint_length
FROM Stints s
JOIN Session_Drivers d
    ON s.session_key = d.session_key
    AND s.driver_number = d.driver_number
WHERE s.session_key = 9496
ORDER BY
    d.full_name,
    s.stint_number;


-- Q3B: Summary of tire strategies

SELECT
    d.full_name,
    d.team_name,
    COUNT(*) AS total_stints,
    COUNT(DISTINCT s.compound) AS compounds_used,
    SUM(s.lap_end - s.lap_start + 1) AS total_stint_laps,
    ROUND(
        AVG(s.lap_end - s.lap_start + 1), 2
    ) AS avg_stint_length
FROM Stints s
JOIN Session_Drivers d
    ON s.session_key = d.session_key
    AND s.driver_number = d.driver_number
WHERE s.session_key = 9496
GROUP BY
    d.session_key,
    d.driver_number,
    d.full_name,
    d.team_name
ORDER BY
    total_stints DESC,
    d.full_name;


-- Q4: Pit lane performance and race position changes

-- Q4A: Compare pit lane performance across drivers
-- Restrict lane durations to a plausible range

SELECT
    d.full_name,
    d.team_name,
    COUNT(*) AS pit_stop_events,
    ROUND(AVG(p.lane_duration), 3) AS avg_pit_lane_duration,
    ROUND(MIN(p.lane_duration), 3) AS fastest_pit_lane_duration
FROM Pit_stops p
JOIN Session_Drivers d
    ON p.session_key = d.session_key
    AND p.driver_number = d.driver_number
WHERE p.session_key = 9496
    AND p.lane_duration BETWEEN 10 AND 120
GROUP BY
    d.driver_number,
    d.full_name,
    d.team_name
ORDER BY avg_pit_lane_duration;


-- Q4B: Track race position changes for a selected driver
-- Max Verstappen (driver_number = 1)

SELECT
    d.full_name,
    pos.observed_at,
    pos.position
FROM Position_updates pos
JOIN Session_Drivers d
    ON pos.session_key = d.session_key
    AND pos.driver_number = d.driver_number
WHERE pos.session_key = 9496
    AND pos.driver_number = 1
ORDER BY pos.observed_at;


-- Q5: Compare teammate lap-time consistency
-- Lower standard deviation indicates more consistent valid lap times.

SELECT
    d.full_name,
    d.team_name,
    COUNT(*) AS valid_laps,
    ROUND(AVG(l.lap_duration), 3) AS avg_lap_time,
    ROUND(STDDEV_POP(l.lap_duration), 3) AS lap_time_stddev
FROM Laps l
JOIN Session_Drivers d
    ON l.session_key = d.session_key
    AND l.driver_number = d.driver_number
JOIN (
    SELECT
        session_key,
        driver_number,
        MIN(lap_duration) AS min_lap_duration
    FROM Laps
    WHERE lap_duration IS NOT NULL
        AND lap_duration > 0
        AND (is_pit_out_lap = 0
            OR is_pit_out_lap IS NULL)
    GROUP BY session_key, driver_number
) m
    ON l.session_key = m.session_key
    AND l.driver_number = m.driver_number
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0
        OR l.is_pit_out_lap IS NULL)
    AND l.lap_duration <= 1.20 * m.min_lap_duration
GROUP BY
    d.driver_number,
    d.full_name,
    d.team_name
ORDER BY
    d.team_name,
    lap_time_stddev ASC;


-- Q6: Compare driver telemetry and driving behavior

-- Q6A: Compare telemetry metrics across drivers

SELECT
    d.full_name,
    d.team_name,
    COUNT(*) AS telemetry_records,
    ROUND(AVG(c.speed), 2) AS avg_speed,
    MAX(c.speed) AS max_speed,
    ROUND(AVG(c.throttle), 2) AS avg_throttle,
    ROUND(AVG(c.rpm), 2) AS avg_rpm,
    ROUND(
        100.0 * SUM(
            CASE WHEN c.throttle = 100 THEN 1 ELSE 0 END
        ) / COUNT(*), 2
    ) AS full_throttle_pct,
    ROUND(
        100.0 * SUM(
            CASE WHEN c.brake = 100 THEN 1 ELSE 0 END
        ) / COUNT(*), 2
    ) AS braking_pct
FROM Car_data c
JOIN Session_Drivers d
    ON c.session_key = d.session_key
    AND c.driver_number = d.driver_number
WHERE c.session_key = 9496
    AND c.speed > 0
    AND c.throttle BETWEEN 0 AND 100
    AND c.brake IN (0, 100)
GROUP BY
    d.driver_number,
    d.full_name,
    d.team_name
ORDER BY avg_speed DESC;


-- Q6B: Compare gear usage across drivers

SELECT
    d.full_name,
    d.team_name,
    c.n_gear AS gear,
    COUNT(*) AS telemetry_records
FROM Car_data c
JOIN Session_Drivers d
    ON c.session_key = d.session_key
    AND c.driver_number = d.driver_number
WHERE c.session_key = 9496
    AND c.speed > 0
    AND c.throttle BETWEEN 0 AND 100
    AND c.brake IN (0, 100)
    AND c.n_gear BETWEEN 1 AND 8
GROUP BY
    d.driver_number,
    d.full_name,
    d.team_name,
    c.n_gear
ORDER BY
    d.full_name,
    c.n_gear;


-- Q6C: Retrieve telemetry within a selected time interval
-- Example: Max Verstappen over a five-minute interval

SELECT
    c.observed_at,
    c.speed,
    c.throttle,
    c.brake,
    c.rpm,
    c.n_gear
FROM Car_data c
WHERE c.session_key = 9496
    AND c.driver_number = 1
    AND c.observed_at >= '2024-04-07 06:00:00'
    AND c.observed_at < '2024-04-07 06:05:00'
ORDER BY c.observed_at;
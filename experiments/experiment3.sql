USE f1_strategy;

-- Experiment 3: Query Rewriting


SHOW INDEX FROM Laps;

-- Original correlated subquery implementations (baseline).

-- Q1: Original query
EXPLAIN ANALYZE
SELECT
    d.full_name,
    d.team_name,
    ROUND(AVG(l.lap_duration), 3) AS avg_lap_time,
    COUNT(*) AS valid_laps
FROM Laps l
JOIN Session_Drivers d
    ON l.session_key = d.session_key
    AND l.driver_number = d.driver_number
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0 OR l.is_pit_out_lap IS NULL)
    AND l.lap_duration <= 1.20 * (
        SELECT MIN(l2.lap_duration)
        FROM Laps l2
        WHERE l2.session_key = l.session_key
            AND l2.driver_number = l.driver_number
            AND l2.lap_duration > 0
            AND (l2.is_pit_out_lap = 0
                OR l2.is_pit_out_lap IS NULL)
    )
GROUP BY
    d.driver_number,
    d.full_name,
    d.team_name
ORDER BY avg_lap_time;

-- Q2: Original query
EXPLAIN ANALYZE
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
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0 OR l.is_pit_out_lap IS NULL)
    AND s.compound IN ('SOFT', 'MEDIUM', 'HARD')
    AND l.lap_duration <= 1.20 * (
        SELECT MIN(l2.lap_duration)
        FROM Laps l2
        WHERE l2.session_key = l.session_key
            AND l2.driver_number = l.driver_number
            AND l2.lap_duration > 0
            AND (l2.is_pit_out_lap = 0
                OR l2.is_pit_out_lap IS NULL)
    )
GROUP BY
    s.compound,
    lap_in_stint
ORDER BY
    s.compound,
    lap_in_stint;

-- Q5: Original query
EXPLAIN ANALYZE
SELECT
    d.team_name,
    d.full_name,
    COUNT(*) AS valid_laps,
    ROUND(AVG(l.lap_duration), 3) AS avg_lap_time,
    ROUND(STDDEV_POP(l.lap_duration), 3) AS lap_time_stddev
FROM Laps l
JOIN Session_Drivers d
    ON l.session_key = d.session_key
    AND l.driver_number = d.driver_number
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0 OR l.is_pit_out_lap IS NULL)
    AND l.lap_duration <= 1.20 * (
        SELECT MIN(l2.lap_duration)
        FROM Laps l2
        WHERE l2.session_key = l.session_key
            AND l2.driver_number = l.driver_number
            AND l2.lap_duration > 0
            AND (l2.is_pit_out_lap = 0
                OR l2.is_pit_out_lap IS NULL)
    )
GROUP BY
    d.session_key,
    d.driver_number,
    d.team_name,
    d.full_name
ORDER BY
    d.team_name,
    lap_time_stddev ASC;

-- Q1: Rewritten 

EXPLAIN ANALYZE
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

-- Q1 Query Rewriting Results
--
-- Run 1: 9.21 ms
-- Run 2: 9.71 ms
-- Run 3: 9.09 ms
-- Run 4: 5.78 ms
-- Run 5: 12.10 ms
--
-- Original average: 44.56 ms
-- Rewritten average: 9.178 ms
-- Execution time reduction: 79.40%
-- Speedup: 4.86x
--
-- Both queries returned identical results:
-- 18 drivers and 814 valid laps.
--
-- The original correlated subquery executed 850 times.
-- The rewritten grouped subquery executed once and
-- materialized 18 driver-level minimum lap durations.
--
-- MySQL automatically generated an index on the
-- materialized derived table.
--
-- Both queries used the original primary indexes
-- on the base tables.


-- Q2: Rewritten

EXPLAIN ANALYZE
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
        AND (is_pit_out_lap = 0 OR is_pit_out_lap IS NULL)
    GROUP BY session_key, driver_number
) m
    ON l.session_key = m.session_key
    AND l.driver_number = m.driver_number
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0 OR l.is_pit_out_lap IS NULL)
    AND l.lap_duration <= 1.20 * m.min_lap_duration
    AND s.compound IN ('SOFT', 'MEDIUM', 'HARD')
GROUP BY s.compound, lap_in_stint
ORDER BY s.compound, lap_in_stint;

-- Q2 Query Rewriting Results
--
-- Run 1: 15.80 ms
-- Run 2: 13.60 ms
-- Run 3: 12.90 ms
-- Run 4: 13.30 ms
-- Run 5: 16.10 ms
--
-- Original average: 52.44 ms
-- Rewritten average: 14.34 ms
-- Execution time reduction: 72.65%
-- Speedup: 3.66x
--
-- Both queries returned identical results:
-- 70 compound and lap-in-stint combinations
-- based on 814 valid laps.
--
-- MySQL automatically generated an index on the
-- materialized derived table.
--
-- Both queries used the original primary indexes
-- on the base tables.



-- Q5:Rewritten

EXPLAIN ANALYZE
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
        AND (is_pit_out_lap = 0 OR is_pit_out_lap IS NULL)
    GROUP BY session_key, driver_number
) m
    ON l.session_key = m.session_key
    AND l.driver_number = m.driver_number
WHERE l.session_key = 9496
    AND l.lap_duration IS NOT NULL
    AND l.lap_duration > 0
    AND (l.is_pit_out_lap = 0 OR l.is_pit_out_lap IS NULL)
    AND l.lap_duration <= 1.20 * m.min_lap_duration
GROUP BY
    d.driver_number,
    d.full_name,
    d.team_name
ORDER BY d.team_name, lap_time_stddev ASC;

-- Q5 Query Rewriting Results
--
-- Run 1: 13.60 ms
-- Run 2: 28.30 ms
-- Run 3: 8.46 ms
-- Run 4: 9.42 ms
-- Run 5: 11.80 ms
--
-- Original average: 53.20 ms
-- Rewritten average: 14.316 ms
-- Execution time reduction: 73.09%
-- Speedup: 3.72x
--
-- Both queries returned identical analytical results:
-- 18 drivers and 814 valid laps, with matching
-- average lap times and lap-time standard deviations.
--
-- MySQL automatically generated an index on the
-- materialized derived table.
--
-- The rewritten query used the original primary
-- indexes on the base tables.



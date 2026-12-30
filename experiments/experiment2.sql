USE f1_strategy;

-- Experiment 2: Lap-time query optimization

-- Target queries: Q1, Q2, and Q5

-- Inspect existing indexes

SHOW INDEX FROM Laps;

-- Q1: Baseline  performance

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

-- Q1 Baseline Results (before secondary index)
-- Run 1: 46.3 ms
-- Run 2: 43.4 ms
-- Run 3: 43.9 ms
-- Run 4: 42.8 ms
-- Run 5: 46.4 ms
-- Average execution time: 44.56 ms
-- Median execution time: 43.9 ms

-- Execution plan observations:
-- Outer query uses PRIMARY index
-- Correlated subquery uses PRIMARY index
-- Initial lap records retrieved: 908
-- Correlated subquery executions: 850
-- Average rows retrieved per subquery lookup: 52.1
-- Approximate cumulative subquery row retrievals: 44285
-- Valid laps after filtering: 814
-- Final output rows: 18
-- Temporary table and sorting required

-- Q2: Baseline  performance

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

-- Q2 Baseline Results (before secondary index)
-- Run 1: 49.9 ms
-- Run 2: 45.8 ms
-- Run 3: 54.3 ms
-- Run 4: 50.8 ms
-- Run 5: 61.4 ms
-- Average execution time: 52.44 ms
-- Median execution time: 50.8 ms

-- Execution plan observations:
-- Outer query uses PRIMARY index on Laps
-- Correlated subquery uses PRIMARY index on Laps
-- Initial lap records retrieved: 908
-- Correlated subquery executions: 850
-- Average rows retrieved per subquery lookup: 52.1
-- Approximate cumulative subquery row retrievals: 44285
-- Valid laps after filtering: 814
-- Stints index lookups: 814
-- Average stint records retrieved per lookup: 3.99
-- Approximate cumulative stint row retrievals: 3248
-- Final output rows: 70
-- Temporary table and sorting required

-- Q5: Baseline  performance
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

-- Q5 Baseline Results (before secondary index)
-- Run 1: 79.3 ms
-- Run 2: 43.6 ms
-- Run 3: 42.1 ms
-- Run 4: 45.6 ms
-- Run 5: 55.4 ms
-- Average execution time: 53.20 ms
-- Median execution time: 45.6 ms

-- Execution plan observations:
-- Outer query uses PRIMARY index on Laps
-- Correlated subquery uses PRIMARY index on Laps
-- Initial lap records retrieved: 908
-- Correlated subquery executions: 850
-- Average rows retrieved per subquery lookup: 52.1
-- Approximate cumulative subquery row retrievals: 44285
-- Valid laps after filtering: 814
-- Final output rows: 18
-- Temporary table and sorting required



-- Experiment 2: Composite secondary index on Laps

CREATE INDEX idx_laps_session_driver_duration
ON Laps (
    session_key,
    driver_number,
    lap_duration,
    is_pit_out_lap
);

SHOW INDEX FROM Laps;


-- Q1: After secondary index 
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

-- Q2: After secondary index 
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

-- Q5: After secondary index 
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

-- Experiment 2 Results: Composite Secondary Index
--
-- Index tested: idx_laps_session_driver_duration
--
-- Query    Before (ms)    After (ms)    Change
-- Q1       44.56          48.70         +9.29%
-- Q2       52.44          56.34         +7.44%
-- Q5       53.20          48.84         -8.20%
--
-- MySQL continued to use the existing primary indexes
-- for all three queries.
--
-- Execution plans, estimated costs, row counts, and
-- correlated subquery execution counts remained unchanged.


DROP INDEX idx_laps_session_driver_duration ON Laps;

SHOW INDEX FROM Laps;

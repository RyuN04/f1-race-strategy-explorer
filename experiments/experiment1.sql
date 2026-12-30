USE f1_strategy;

-- Physical-Design Experiment 1
-- telemetry retrieval within selected time interval

-- eval secondary composite index

EXPLAIN ANALYZE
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

-- Baseline performance (before composite index)
-- Existing index: fk_car_drivers
-- Access type: ref
-- Key length: 8
-- Estimated rows: 41063
-- Actual rows retrieved by index: 41078
-- Final result rows: 1132
-- Rows filtered out: 39946
-- Estimated cost: 721
-- Additional sorting: Using filesort

-- Execution times from EXPLAIN ANALYZE:
-- Run 1: 142.0 ms
-- Run 2: 105.0 ms
-- Run 3: 58.8 ms
-- Run 4: 60.6 ms
-- Run 5: 58.8 ms

-- Mean execution time: 85.04 ms
-- Median execution time: 60.60 ms
-- Mean of last three runs: 59.40 ms
-- Minimum execution time: 58.80 ms
-- Maximum execution time: 142.00 ms


-- Experiment 1: alternative physical design (secondary composite index)


CREATE INDEX idx_car_session_driver_time
ON Car_data (
    session_key,
    driver_number,
    observed_at
);

SHOW INDEX FROM Car_data;

-- Execution plan after index

EXPLAIN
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

-- Actual execution performance after index

EXPLAIN ANALYZE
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

-- Optimized performance results (after composite index)
-- Index: idx_car_session_driver_time
-- Access type: range
-- Key length: 17
-- Estimated rows: 1132
-- Actual rows returned by index range scan: 1132
-- Final result rows: 1132
-- Estimated cost: 510
-- Extra: Using index condition
-- Additional sorting: Not required

-- Execution times from EXPLAIN ANALYZE:
-- Run 1: 33.80 ms
-- Run 2: 4.98 ms
-- Run 3: 10.50 ms
-- Run 4: 6.15 ms
-- Run 5: 5.61 ms

-- Mean execution time: 12.208 ms
-- Median execution time: 6.15 ms
-- Mean of last three runs: 7.42 ms
-- Minimum execution time: 4.98 ms
-- Maximum execution time: 33.80 ms

-- Before and after comparison:
-- Mean execution time reduction: 85.64%
-- Mean execution speedup: 6.97x
-- Reduction in rows retrieved by index access: 97.24%
-- Estimated query cost reduction: 29.26%

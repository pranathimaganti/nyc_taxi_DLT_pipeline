-- BRONZE LAYER — INGEST RAW DATA (STREAMING)
-- The Bronze layer is the initial layer of our pipeline. In this step, we collect the raw files from Volumes into a streaming DLT table. The data is simply ingested without any preprocessing, cleaning, or transformations. This acts as the raw snapshot of the NYC taxi trip records.

CREATE OR REFRESH STREAMING TABLE bronze_trips
COMMENT "Bronze: Raw NYC taxi Delta data from Volumes"
AS
SELECT *
FROM STREAM(delta.`/Volumes/pranathi28/default/new/taxi_raw`);


-- SILVER LAYER 1 — CLEAN TRIPS (REMOVE INVALID DISTANCE VALUES)
-- Many taxi datasets contain invalid rows such as negative or zero distances. Here we enforce a simple quality expectation: trip_distance must be greater than 0. Any row that violates this rule is dropped automatically. This step produces a cleaner and more reliable version of the data for further analysis.


CREATE OR REFRESH STREAMING TABLE silver_cleaned
COMMENT "Silver: Clean trips with valid distance"
TBLPROPERTIES (
  "quality.expectations.valid_distance" = "trip_distance > 0",
  "quality.expectations.valid_distance.onFail" = "drop"
)
AS
SELECT *
FROM STREAM(LIVE.bronze_trips);


-- SILVER LAYER 2 — FLAG SUSPICIOUS RIDES (STREAMING)
-- Some rides look suspicious because the fare is extremely high compared to the distance Example: A 1 km ride costing ₹2000 is clearly abnormal. We classify any ride where fare_amount > 10 × trip_distance as "suspicious".This helps us identify possible fraud, incorrect meter readings, or anomalies.


CREATE OR REFRESH STREAMING TABLE silver_suspicious
COMMENT "Silver: Suspicious rides based on fare vs distance"
AS
SELECT
    tpep_pickup_datetime,
    pickup_zip,
    dropoff_zip,
    trip_distance,
    fare_amount,
    CASE 
        WHEN fare_amount > trip_distance * 10 THEN TRUE
        ELSE FALSE
    END AS is_suspicious
FROM STREAM(LIVE.silver_cleaned);


-- SILVER LAYER 3 — WEEKLY AGGREGATES (MATERIALIZED VIEW)
-- Weekly analysis helps observe patterns and trends, such as: What is the average fare each week? Are distances increasing during certain periods? This table groups rides by week and computes average fare and distance values.


CREATE OR REFRESH MATERIALIZED VIEW silver_weekly_stats
COMMENT "Silver: Weekly aggregated statistics"
AS
SELECT
    date_trunc("week", tpep_pickup_datetime) AS week,
    AVG(fare_amount) AS avg_amount,
    AVG(trip_distance) AS avg_distance
FROM LIVE.silver_cleaned
GROUP BY week
ORDER BY week;


-- GOLD LAYER — FINAL BUSINESS TABLE (TOP 3 HIGHEST FARE RIDES)
-- The Gold layer produces a final polished dataset for business reporting. Here we extract the top 3 highest fare rides across the data and enrich them with weekly statistics such as the average fare and distance for their respective week. This table is useful for dashboards, anomaly analysis, or executive reporting.

CREATE OR REPLACE MATERIALIZED VIEW gold_top3
COMMENT "Gold: Top 3 highest fare rides with weekly stats"
AS
SELECT
    ws.week,
    ROUND(ws.avg_amount, 2) AS avg_amount,
    ROUND(ws.avg_distance, 3) AS avg_distance,
    s.fare_amount,
    s.trip_distance,
    s.pickup_zip,
    s.dropoff_zip
FROM LIVE.silver_suspicious AS s
LEFT JOIN LIVE.silver_weekly_stats AS ws
    ON date_trunc("week", s.tpep_pickup_datetime) = ws.week
ORDER BY s.fare_amount DESC
LIMIT 3;

-- Correct catalog + schema
USE CATALOG pranathi28;
USE SCHEMA default;

-- 1. Total rows in Bronze vs Silver
SELECT
  (SELECT COUNT(*) FROM pranathi28.default.bronze_trips) AS bronze_rows,
  (SELECT COUNT(*) FROM pranathi28.default.silver_cleaned) AS silver_rows;

-- 2. Rows dropped by expectation
SELECT
  (SELECT COUNT(*) FROM pranathi28.default.bronze_trips)
  - (SELECT COUNT(*) FROM pranathi28.default.silver_cleaned)
  AS dropped_due_to_invalid_distance;

-- 3. Suspicious ride count
SELECT COUNT(*) AS suspicious_rides
FROM pranathi28.default.silver_suspicious
WHERE is_suspicious = TRUE;

-- 4. Total cleaned trips
SELECT COUNT(*) AS cleaned_trips
FROM pranathi28.default.silver_cleaned;

-- 5. Weekly stats preview
SELECT *
FROM pranathi28.default.silver_weekly_stats
ORDER BY week
LIMIT 10;

-- 6. Percentage of suspicious rides
SELECT
  (SELECT COUNT(*) FROM pranathi28.default.silver_suspicious WHERE is_suspicious = TRUE)
    * 100.0 /
  (SELECT COUNT(*) FROM pranathi28.default.silver_cleaned)
    AS suspicious_percentage;

-- 7. Top 3 rides from Gold
SELECT *
FROM pranathi28.default.gold_top3;


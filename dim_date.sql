{{ config(materialized='table') }}

-- Date dimension
-- Grain: 1 row per calendar date

WITH distinct_dates AS (
  SELECT DISTINCT
    DATE(timestamp) AS dt
  FROM {{ ref('stg_order') }}
  WHERE timestamp IS NOT NULL
    -- Filter valid dates only
    AND DATE(timestamp) >= '2015-01-01'
    AND DATE(timestamp) <= CURRENT_DATE()
)

SELECT
  -- Primary key
  dt AS date,
  
  -- Date key (YYYYMMDD format)
  CAST(FORMAT_DATE('%Y%m%d', dt) AS INT64) AS date_key,
  
  -- Calendar attributes
  EXTRACT(YEAR FROM dt) AS year,
  EXTRACT(QUARTER FROM dt) AS quarter,
  EXTRACT(MONTH FROM dt) AS month,
  EXTRACT(WEEK FROM dt) AS week_of_year,
  EXTRACT(DAY FROM dt) AS day,
  EXTRACT(DAYOFWEEK FROM dt) AS day_of_week,
  
  -- Formatted names
  FORMAT_DATE('%A', dt) AS weekday,
  FORMAT_DATE('%B', dt) AS month_name,
  FORMAT_DATE('%Y-%m', dt) AS year_month,
  FORMAT_DATE('%Y-Q%Q', dt) AS year_quarter,
  
  -- Flags
  CASE WHEN EXTRACT(DAYOFWEEK FROM dt) IN (1, 7) THEN TRUE ELSE FALSE END AS is_weekend
  
FROM distinct_dates
ORDER BY dt

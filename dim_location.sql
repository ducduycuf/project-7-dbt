{{ config(materialized='table') }}

-- Location dimension
-- Grain: 1 row per unique (country, region, city) combination
-- Multiple IPs can map to same location

WITH base AS (
  SELECT 
    -- Handle empty/null values consistently
    CASE 
      WHEN country IS NULL OR TRIM(country) = '' OR country = '-' THEN 'unknown'
      ELSE LOWER(TRIM(country))
    END AS country,
    CASE 
      WHEN region IS NULL OR TRIM(region) = '' OR region = '-' THEN 'unknown'
      ELSE LOWER(TRIM(region))
    END AS region,
    CASE 
      WHEN city IS NULL OR TRIM(city) = '' OR city = '-' THEN 'unknown'
      ELSE LOWER(TRIM(city))
    END AS city,
    COUNT(DISTINCT ip_address) AS ip_count
  FROM {{ ref('stg_location') }}
  WHERE ip_address IS NOT NULL
  GROUP BY 1, 2, 3
)

SELECT
  -- Surrogate key - guaranteed unique
  CONCAT(country, '|', region, '|', city) AS location_sk,
  
  -- Alternative ID format
  CONCAT(country, '-', region, '-', city) AS location_id,
  
  -- Attributes
  country,
  region,
  city,
  ip_count
FROM base

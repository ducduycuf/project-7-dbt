{{ config(materialized='view') }}

WITH src AS (
  SELECT *
  FROM {{ source('glamira_src', 'ip_locations') }}
)

SELECT
  SAFE_CAST(ip AS STRING) AS ip_address,
  LOWER(TRIM(SAFE_CAST(country AS STRING))) AS country,
  LOWER(TRIM(SAFE_CAST(region AS STRING))) AS region,
  LOWER(TRIM(SAFE_CAST(city AS STRING))) AS city,
  CURRENT_TIMESTAMP() AS dbt_loaded_at
FROM src
WHERE ip IS NOT NULL
  AND TRIM(SAFE_CAST(ip AS STRING)) != ''

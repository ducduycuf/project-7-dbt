{{ config(materialized='view') }}

SELECT
  CAST(react_fields.product_id AS INT64) AS product_id,
  react_fields.name AS product_name,
  react_fields.sku,
  react_fields.store_code,
  react_fields.category_name,
  SAFE_CAST(
    CASE
      WHEN CAST(react_fields.price AS STRING) LIKE '%.%,%' THEN
        REGEXP_REPLACE(REGEXP_REPLACE(CAST(react_fields.price AS STRING), r'\.', ''), r',', '.')
      WHEN CAST(react_fields.price AS STRING) LIKE '%,%' AND NOT CAST(react_fields.price AS STRING) LIKE '%.%' THEN
        REGEXP_REPLACE(CAST(react_fields.price AS STRING), r',', '.')
      WHEN CAST(react_fields.price AS STRING) LIKE '%,%' AND CAST(react_fields.price AS STRING) LIKE '%.%' THEN
        REGEXP_REPLACE(CAST(react_fields.price AS STRING), r',', '')
      ELSE
        CAST(react_fields.price AS STRING)
    END AS FLOAT64
  ) AS price,
  CAST(crawled_at AS TIMESTAMP) AS crawled_at,
  status,
  CURRENT_TIMESTAMP() AS dbt_loaded_at
FROM {{ source('glamira_src', 'product_collection') }}
WHERE react_fields.product_id IS NOT NULL
  AND react_fields.name IS NOT NULL
  AND status = 'OK'

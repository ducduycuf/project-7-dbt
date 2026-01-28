{{ config(materialized='table') }}

-- Order dimension
-- Grain: 1 row per order_id
-- Note: Some order_ids have multiple different customers (data quality issue)
-- We take the MOST RECENT record for each order_id

WITH order_data AS (
  SELECT
    order_id,
    customer_email,
    device_id,
    local_time,
    currency,
    store_id,
    timestamp,
    dbt_loaded_at,
    -- Rank by most recent timestamp
    ROW_NUMBER() OVER (
      PARTITION BY order_id 
      ORDER BY timestamp DESC, dbt_loaded_at DESC
    ) AS rn
  FROM {{ ref('stg_order') }}
  WHERE order_id IS NOT NULL
    AND TRIM(order_id) != ''
),

-- Get one record per order (most recent)
deduplicated AS (
  SELECT *
  FROM order_data
  WHERE rn = 1
),

-- Also get aggregated stats
order_stats AS (
  SELECT
    order_id,
    COUNT(DISTINCT customer_email) AS distinct_emails,
    COUNT(DISTINCT device_id) AS distinct_devices,
    COUNT(*) AS total_line_items,
    MIN(timestamp) AS first_timestamp,
    MAX(timestamp) AS last_timestamp
  FROM {{ ref('stg_order') }}
  WHERE order_id IS NOT NULL
  GROUP BY order_id
)

SELECT
  -- Primary key - guaranteed unique
  d.order_id AS order_pk,
  
  -- Attributes from most recent record
  LOWER(TRIM(d.customer_email)) AS customer_email,
  d.device_id,
  d.local_time,
  d.currency,
  d.store_id,
  
  -- Timestamps
  d.timestamp AS order_timestamp,
  s.first_timestamp,
  s.last_timestamp,
  
  -- Stats (for data quality monitoring)
  s.total_line_items,
  s.distinct_emails,
  s.distinct_devices,
  -- Flag potential data quality issues
  CASE WHEN s.distinct_emails > 1 OR s.distinct_devices > 1 THEN TRUE ELSE FALSE END AS has_data_quality_issue,
  
  -- Audit
  d.dbt_loaded_at
  
FROM deduplicated d
JOIN order_stats s ON d.order_id = s.order_id

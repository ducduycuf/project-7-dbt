{{
  config(
    materialized='table',
    description='Sales fact table - grain: one row per order line item'
  )
}}

WITH orders AS (
  SELECT
    event_id,
    order_id,
    product_id,
    user_email,
    device_id,
    ip_address,
    timestamp,
    amount,
    quantity,
    unit_price,
    status,
    currency,
    store_id
  FROM {{ ref('stg_order') }}
),

-- Get location by IP with cleaned values
locations AS (
  SELECT
    ip_address,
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
    END AS city
  FROM {{ ref('stg_location') }}
)

SELECT
  -- Primary key (unique per line item)
  CONCAT(o.order_id, '_', CAST(o.product_id AS STRING), '_', o.event_id) AS sales_id,
  
  -- Foreign keys
  o.order_id,
  CAST(o.product_id AS INT64) AS product_id,
  
  -- Customer surrogate key (matches dim_customer logic)
  TO_HEX(MD5(CONCAT(
    COALESCE(o.user_email, ''), 
    '|', 
    COALESCE(o.device_id, '')
  ))) AS customer_sk,
  
  -- Location surrogate key (matches dim_location logic)
  CONCAT(
    COALESCE(l.country, 'unknown'), '|',
    COALESCE(l.region, 'unknown'), '|',
    COALESCE(l.city, 'unknown')
  ) AS location_sk,
  
  -- Date key
  DATE(o.timestamp) AS order_date,
  
  -- Measures
  o.amount,
  o.quantity,
  o.unit_price,
  
  -- Degenerate dimensions
  o.status,
  o.currency,
  o.store_id,
  
  -- Audit
  o.timestamp AS order_timestamp

FROM orders o
LEFT JOIN locations l 
  ON o.ip_address = l.ip_address

WHERE o.amount IS NOT NULL
  AND o.product_id IS NOT NULL
  AND o.order_id IS NOT NULL
  AND TRIM(o.order_id) != ''
  -- Filter valid dates
  AND DATE(o.timestamp) >= '2015-01-01'
  AND DATE(o.timestamp) <= CURRENT_DATE()

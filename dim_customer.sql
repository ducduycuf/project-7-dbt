{{ config(materialized='table') }}

-- Customer dimension
-- Grain: 1 row per unique customer_sk (derived from email + device_id)
-- Includes ALL customers that appear in orders

WITH order_customers AS (
  SELECT 
    COALESCE(user_email, '') AS user_email,
    COALESCE(device_id, '') AS device_id,
    ip_address,
    timestamp,
    order_id
  FROM {{ ref('stg_order') }}
),

aggregated AS (
  SELECT 
    user_email,
    device_id,
    -- Generate the same customer_sk as fact_sales
    TO_HEX(MD5(CONCAT(user_email, '|', device_id))) AS customer_sk,
    ARRAY_AGG(ip_address ORDER BY timestamp DESC LIMIT 1)[SAFE_OFFSET(0)] AS last_ip_address,
    MIN(timestamp) AS first_seen_at,
    MAX(timestamp) AS last_seen_at,
    COUNT(DISTINCT order_id) AS total_orders,
    COUNT(DISTINCT ip_address) AS distinct_ip_count
  FROM order_customers
  GROUP BY user_email, device_id
)

SELECT
  customer_sk,
  DENSE_RANK() OVER (ORDER BY user_email, device_id) AS user_id_db,
  CASE 
    WHEN user_email = '' THEN '[No Email]' 
    ELSE user_email 
  END AS user_email,
  CASE 
    WHEN device_id = '' THEN '[No Device]' 
    ELSE device_id 
  END AS device_id,
  last_ip_address,
  first_seen_at,
  last_seen_at,
  total_orders,
  distinct_ip_count,
  CASE 
    WHEN user_email = '' THEN TRUE 
    ELSE FALSE 
  END AS is_anonymous
FROM aggregated
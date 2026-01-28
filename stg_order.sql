{{ config(materialized='view') }}

WITH src AS (
  SELECT *
  FROM {{ source('glamira_src', 'main_collection') }}
  WHERE collection = 'checkout_success'
),

flatten AS (
  SELECT
    _id,
    order_id,
    email_address,
    ip,
    store_id,
    device_id,
    referrer_url,
    currency,
    time_stamp,
    local_time,

    -- nested product cart
    cp.element.product_id AS product_id,
    SAFE_CAST(cp.element.price AS FLOAT64) AS unit_price,
    SAFE_CAST(cp.element.amount AS INT64) AS quantity,

    current_timestamp() AS dbt_loaded_at
  FROM src,
  UNNEST(cart_products.list) AS cp
),

clean AS (
  SELECT
    _id AS event_id,
    order_id,
    product_id,

    -- timestamps - data is in SECONDS (10 digits)
    SAFE_CAST(time_stamp AS INT64) AS event_timestamp,
    TIMESTAMP_SECONDS(SAFE_CAST(time_stamp AS INT64)) AS timestamp,
    
    SAFE_CAST(local_time AS STRING) AS local_time,

    -- price normalize
    COALESCE(SAFE_CAST(quantity AS INT64), 1) AS quantity,
    SAFE_CAST(unit_price AS FLOAT64) AS unit_price,
    COALESCE(SAFE_CAST(quantity AS INT64), 1) * SAFE_CAST(unit_price AS FLOAT64) AS amount,

    -- location
    SAFE_CAST(ip AS STRING) AS ip_address,

    -- customer
    LOWER(TRIM(SAFE_CAST(email_address AS STRING))) AS user_email,
    SAFE_CAST(email_address AS STRING) AS customer_email,

    -- store
    SAFE_CAST(store_id AS STRING) AS store_id,

    -- attribution
    referrer_url,
    SAFE_CAST(device_id AS STRING) AS device_id,
    currency,

    -- status
    'completed' AS status,

    dbt_loaded_at
  FROM flatten
)

SELECT *
FROM clean
WHERE order_id IS NOT NULL
  AND TRIM(order_id) != ''
  AND product_id IS NOT NULL
  AND unit_price IS NOT NULL

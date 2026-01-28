{{ config(materialized='table') }}

-- Product dimension
-- Grain: 1 row per product_id
-- Includes ALL products that appear in orders (even if not in product catalog)

WITH catalog_products AS (
  -- Products from product_collection (with full info)
  SELECT
    product_id,
    product_name,
    category_name,
    sku,
    price,
    store_code,
    crawled_at,
    dbt_loaded_at,
    ROW_NUMBER() OVER (
      PARTITION BY product_id 
      ORDER BY crawled_at DESC, dbt_loaded_at DESC
    ) AS rn
  FROM {{ ref('stg_product') }}
  WHERE product_id IS NOT NULL
),

known_products AS (
  SELECT
    product_id,
    product_name,
    category_name,
    sku,
    price,
    store_code,
    crawled_at,
    dbt_loaded_at
  FROM catalog_products
  WHERE rn = 1
),

-- All product_ids from orders
order_products AS (
  SELECT DISTINCT
    CAST(product_id AS INT64) AS product_id
  FROM {{ ref('stg_order') }}
  WHERE product_id IS NOT NULL
),

-- Products in orders but NOT in catalog
missing_products AS (
  SELECT 
    op.product_id
  FROM order_products op
  LEFT JOIN known_products kp ON op.product_id = kp.product_id
  WHERE kp.product_id IS NULL
)

-- Known products (from catalog)
SELECT
  product_id,
  product_name,
  category_name,
  sku,
  price,
  store_code,
  crawled_at,
  dbt_loaded_at,
  FALSE AS is_missing_from_catalog
FROM known_products

UNION ALL

-- Missing products (in orders but not in catalog)
SELECT
  product_id,
  CONCAT('[Unknown Product #', CAST(product_id AS STRING), ']') AS product_name,
  '[Unknown Category]' AS category_name,
  NULL AS sku,
  NULL AS price,
  NULL AS store_code,
  NULL AS crawled_at,
  CURRENT_TIMESTAMP() AS dbt_loaded_at,
  TRUE AS is_missing_from_catalog
FROM missing_products

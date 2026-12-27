-- ============================================================
-- 01_data_checks.sql
-- Project : E-commerce funnel, retention and revenue analysis
-- Dialect : BigQuery (GoogleSQL)
-- Source  : bigquery-public-data.thelook_ecommerce (synthetic),
--           copied into the dataset `ecom`
-- Purpose : Check the data can be trusted before analysing it
-- ============================================================


-- A. What period do the orders cover?
-- Result: 2019-01-10 to 2026-12-24 (2,905 days).
-- Jan 2019 and Dec 2026 are partial months: exclude from monthly trends.
SELECT
  MIN(DATE(created_at)) AS min_created_at,
  MAX(DATE(created_at)) AS max_created_at,
  DATE_DIFF(MAX(DATE(created_at)), MIN(DATE(created_at)), DAY) AS days_covered
FROM ecom.orders;


-- B. How are orders split by status?
-- Result: Shipped 29.91%, Complete 25.17%, Processing 20.07%,
--         Cancelled 14.93%, Returned 9.91% (124,610 orders).
WITH status_counts AS (
  SELECT
    status,
    COUNT(*) AS orders
  FROM ecom.orders
  GROUP BY status
)
SELECT
  status,
  orders,
  ROUND(100 * orders / SUM(orders) OVER (), 2) AS pct_of_total
FROM status_counts
ORDER BY orders DESC;


-- C. Are there order items without a matching order?
-- Result: 0. An inner join to orders will not drop any items.
SELECT
  COUNT(*) AS unmatched_order_items
FROM ecom.order_items AS oi
LEFT JOIN ecom.orders AS o
  ON oi.order_id = o.order_id
WHERE o.order_id IS NULL;


-- D. How many Shipped and Processing orders are over 30 days old?
-- Result: Shipped 34,230 (91.84%), Processing 23,035 (92.09%).
-- Status is not a reliable timeline, so the return rate is given as a range.
SELECT
  status,
  COUNTIF(DATE(created_at) < DATE '2026-11-24') AS old_orders,
  ROUND(100 * COUNTIF(DATE(created_at) < DATE '2026-11-24') / COUNT(*), 2) AS pct_old
FROM ecom.orders
WHERE status IN ('Shipped', 'Processing')
GROUP BY status;


-- E. Does any order_id appear more than once?
-- Result: no rows. Joining to orders will not double-count revenue.
SELECT
  order_id,
  COUNT(*) AS row_count
FROM ecom.orders
GROUP BY order_id
HAVING COUNT(*) > 1;


-- F. Do item and order statuses disagree?
-- Result: 0 mismatches. Either status column can be used.
SELECT
  COUNT(*) AS mismatched_items
FROM ecom.order_items AS oi
INNER JOIN ecom.orders AS o
  ON oi.order_id = o.order_id
WHERE oi.status != o.status;


-- G. What event types exist, and which have no user?
-- Result (events / sessions / events without a user):
--   product     840,867 / 680,347 / 500,000
--   department  590,959 / 430,439 / 250,092
--   cart        590,438 / 429,918 / 249,571
--   purchase    180,347 / 180,347 / 0
--   cancel      124,407 / 124,407 / 124,407
--   home         87,279 /  87,279 / 0
-- Purchases always have a user and cancels never do: investigated in H.
SELECT
  event_type,
  COUNT(*) AS events,
  COUNT(DISTINCT session_id) AS sessions,
  COUNTIF(user_id IS NULL) AS events_without_user
FROM ecom.events
GROUP BY event_type
ORDER BY sessions DESC;


-- H. Do only identified sessions buy?
-- Result: Anonymous  500,000 sessions,   0% purchase.
--         Identified 180,347 sessions, 100% purchase. No mixed sessions.
-- This is a data artifact, so conversion is not split by login status.
WITH session_summary AS (
  SELECT
    session_id,
    CASE
      WHEN COUNTIF(user_id IS NOT NULL) = 0 THEN 'Anonymous'
      WHEN COUNTIF(user_id IS NULL) = 0 THEN 'Identified'
      ELSE 'Mixed'
    END AS session_type,
    COUNTIF(event_type = 'purchase') > 0 AS has_purchase
  FROM ecom.events
  GROUP BY session_id
)
SELECT
  session_type,
  COUNT(*) AS sessions,
  COUNTIF(has_purchase) AS purchasing_sessions,
  ROUND(100 * COUNTIF(has_purchase) / COUNT(*), 2) AS conversion_pct
FROM session_summary
GROUP BY session_type
ORDER BY sessions DESC;


-- I. Does a purchase event represent an order or an item?
-- Result: 180,347 purchase events, 124,610 orders, 180,347 order items.
-- Purchase events appear to be per item, so session conversion
-- should not be read as order conversion.
SELECT
  (SELECT COUNT(*) FROM ecom.events WHERE event_type = 'purchase') AS purchase_events,
  (SELECT COUNT(*) FROM ecom.orders) AS orders,
  (SELECT COUNT(*) FROM ecom.order_items) AS order_items;

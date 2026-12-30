-- ============================================================
-- 02_funnel.sql
-- Question : Where does the store lose the most sessions, and does
--            it differ by traffic source, browser or month?
-- Dialect  : BigQuery (GoogleSQL)
-- Unit     : one session. A session counts once per stage.
--
-- Finding  : Cart to purchase is the weakest step: 58.1% of cart
--            sessions do not buy. The loss is almost the same in every
--            channel and browser, so it is a site-wide problem.
-- ============================================================


-- 1. One row per session, with a 1/0 flag for each stage
CREATE OR REPLACE TABLE ecom.session_funnel AS
SELECT
  session_id,
  DATE_TRUNC(DATE(MIN(created_at)), MONTH) AS session_month,
  ANY_VALUE(traffic_source) AS traffic_source,
  ANY_VALUE(browser) AS browser,
  COUNT(DISTINCT traffic_source) AS source_count,
  COUNT(DISTINCT browser) AS browser_count,
  MAX(IF(event_type = 'product', 1, 0)) AS viewed_product,
  MAX(IF(event_type = 'cart', 1, 0)) AS added_to_cart,
  MAX(IF(event_type = 'purchase', 1, 0)) AS purchased
FROM ecom.events
GROUP BY session_id;


-- 2. Can the session table be trusted?
-- Result: 680,347 sessions, and 0 in all four checks.
-- No session skips a stage, and each has one source and one browser.
SELECT
  COUNT(*) AS sessions,
  COUNTIF(added_to_cart = 1 AND viewed_product = 0) AS cart_without_product,
  COUNTIF(purchased = 1 AND added_to_cart = 0) AS purchase_without_cart,
  COUNTIF(source_count > 1) AS multi_source_sessions,
  COUNTIF(browser_count > 1) AS multi_browser_sessions
FROM ecom.session_funnel;


-- 3. Overall funnel with drop-off
-- Result: Product  680,347
--         Cart     429,918 (63.2% of previous, 250,429 lost)
--         Purchase 180,347 (41.9% of previous, 249,571 lost)
WITH stages AS (
  SELECT 1 AS stage_no, 'Product' AS stage, SUM(viewed_product) AS sessions
  FROM ecom.session_funnel
  UNION ALL
  SELECT 2, 'Cart', SUM(added_to_cart) FROM ecom.session_funnel
  UNION ALL
  SELECT 3, 'Purchase', SUM(purchased) FROM ecom.session_funnel
)
SELECT
  stage,
  sessions,
  LAG(sessions) OVER (ORDER BY stage_no) - sessions AS sessions_lost,
  ROUND(100 * sessions / LAG(sessions) OVER (ORDER BY stage_no), 1) AS pct_of_previous,
  ROUND(100 * sessions / FIRST_VALUE(sessions) OVER (ORDER BY stage_no), 1) AS pct_of_start
FROM stages
ORDER BY stage_no;


-- 4. Funnel by traffic source and browser
-- Result: overall conversion is 26.4% to 26.7% in every segment.
-- The differences are too small to act on.
WITH segments AS (
  SELECT 'Traffic source' AS segment_type, traffic_source AS segment,
         viewed_product, added_to_cart, purchased
  FROM ecom.session_funnel
  UNION ALL
  SELECT 'Browser', browser, viewed_product, added_to_cart, purchased
  FROM ecom.session_funnel
)
SELECT
  segment_type,
  segment,
  SUM(viewed_product) AS product_sessions,
  ROUND(100 * SUM(added_to_cart) / SUM(viewed_product), 1) AS product_to_cart_pct,
  ROUND(100 * SUM(purchased) / SUM(added_to_cart), 1) AS cart_to_purchase_pct,
  ROUND(100 * SUM(purchased) / SUM(viewed_product), 1) AS overall_pct
FROM segments
GROUP BY segment_type, segment
ORDER BY segment_type, product_sessions DESC;


-- 5. Monthly trend, last 24 full months
-- Result: overall conversion appears to rise from 31.8% to 60.5%.
-- Do not report this as an improvement: see query 6.
SELECT
  session_month,
  SUM(viewed_product) AS product_sessions,
  SUM(purchased) AS purchase_sessions,
  ROUND(100 * SUM(added_to_cart) / SUM(viewed_product), 1) AS product_to_cart_pct,
  ROUND(100 * SUM(purchased) / SUM(added_to_cart), 1) AS cart_to_purchase_pct,
  ROUND(100 * SUM(purchased) / SUM(viewed_product), 1) AS overall_pct
FROM ecom.session_funnel
WHERE session_month BETWEEN DATE '2024-12-01' AND DATE '2026-11-01'
GROUP BY session_month
ORDER BY session_month;


-- 6. Why does conversion rise?
-- Result: buying sessions grow from 2,474 to 7,994 a month, while
-- non-buying sessions stay flat (4,743 to 5,456) and about half of them
-- add to cart in every month.
-- The rise comes from the changing mix of sessions in the synthetic data,
-- not from evidence that visitors became more likely to buy.
SELECT
  session_month,
  COUNTIF(purchased = 1) AS buying_sessions,
  COUNTIF(purchased = 0) AS non_buying_sessions,
  ROUND(100 * COUNTIF(purchased = 0 AND added_to_cart = 1)
            / COUNTIF(purchased = 0), 1) AS non_buyer_cart_pct
FROM ecom.session_funnel
WHERE session_month BETWEEN DATE '2024-12-01' AND DATE '2026-11-01'
GROUP BY session_month
ORDER BY session_month;

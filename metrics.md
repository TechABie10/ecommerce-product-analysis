# Metric Definitions

**Project:** E-commerce funnel, retention and revenue analysis
**Source:** `bigquery-public-data.thelook_ecommerce` (synthetic data)
**Order data covers:** 2019-01-10 to 2026-12-24
**Monthly trends use:** February 2019 to November 2026 (full months only)

## Revenue

| Metric | Definition |
|---|---|
| Booked revenue | Sum of `order_items.sale_price` where status is Complete, Shipped or Processing. Used for trends. |
| Realised revenue | Sum of `order_items.sale_price` where status is Complete. Strict view. |
| Average order value | Booked revenue / distinct orders with a booked status |

Cancelled and Returned are excluded from both revenue metrics.

## Returns

| Metric | Definition | Current value |
|---|---|---|
| Return rate, upper figure | Returned / (Complete + Returned) orders | 28.2% |
| Return rate, lower figure | Returned / (Complete + Shipped + Returned) orders | 15.2% |

Reported as a range because we cannot tell whether Shipped orders were delivered.

## Funnel

The unit is one session (`session_id`). A session counts once per stage, however many events it has.

| Metric | Definition | Current value |
|---|---|---|
| Product to cart rate | Sessions with a cart event / sessions with a product event | 63.2% |
| Cart to purchase rate | Sessions with a purchase event / sessions with a cart event | 41.9% |
| Session conversion rate | Sessions with a purchase event / sessions with a product event | 26.5% |

The home page is not a funnel stage, because most sessions do not include it.

## Customers

| Metric | Definition |
|---|---|
| Customer | A user with at least one order that was not Cancelled |
| Repeat purchase rate | Customers with 2 or more non-cancelled orders / all customers |
| Cohort | Customers grouped by the month of their first non-cancelled order |
| Month N retention | Share of a cohort that ordered again in the Nth calendar month after its first order month |

Returned orders count as purchases here, because the customer did choose to buy.

## Data checks

| Check | Result |
|---|---|
| Duplicate `order_id` in `orders` | 0 |
| `order_items` with no matching order | 0 |
| Items whose status differs from their order | 0 |

## Known limitations

1. **The data is synthetic.** Findings show the method, not real customer behaviour.
2. **Order status is not a reliable timeline.** About 92% of Shipped and Processing orders are more than 30 days old.
3. **Conversion cannot be split by login status.** All 180,347 identified sessions purchase, and none of the 500,000 anonymous sessions do. This is a data artifact.
4. **Purchase events appear to represent items, not orders.** There are 180,347 purchase events and 180,347 order items, but only 124,610 orders. Session conversion therefore should not be read as order conversion.
5. **Conversion is unusually high.** Do not compare the 26.5% with real e-commerce benchmarks.
6. **January 2019 and December 2026 are partial months.** Both are excluded from monthly trends.
7. **The rise in monthly conversion is not a real improvement.** It goes from 31.8% (December 2024) to 60.5% (November 2026) because buying sessions grow while non-buying sessions stay flat at about 5,200 a month. This comes from how the data was generated.

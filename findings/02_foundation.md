# SaaS Churn & Retention — Foundation Analysis

## 1. Reporting Context

**Reporting date:** 19 April 2026
**Monthly churn analysis period:** May 2025 – March 2026
**Data source:** Legacy SaaS PostgreSQL dataset (`saas` schema)

April 2026 is treated as a partial month and excluded from the monthly churn trend.

### 1.1 Schema Overview

| Table | Rows | Grain |
|---|---:|---|
| `legacy_companies` | 200 | One row per company |
| `legacy_subscriptions` | 500 | One row per subscription |
| `legacy_events` | 15,028 | One row per product/system event |
| `legacy_invoices` | 1,500 | One row per invoice |
| `legacy_support_tickets` | 300 | One row per support ticket |

Subscription records are not equivalent to unique companies. A company may have multiple subscriptions over time, overlapping subscriptions, plan changes, and reactivations. Company-level churn therefore requires reconstructing continuous paid coverage rather than simply counting subscriptions marked `churned`.

## 2. Metric Definitions

### Active paid company

A company with at least one paid subscription covering the reporting date. A subscription is considered active when:

- Its status is `active`.
- Its start date is on or before the reporting date.
- Its end date is either null or on or after the reporting date.

A company is counted once, even if it has multiple active paid subscriptions.

### Churned paid company

A company that had paid subscription coverage at the beginning of a calendar month but whose continuous paid coverage ended during that month.

Overlapping and back-to-back paid subscriptions are treated as continuous coverage. Switching between paid plans does not, by itself, count as company churn.

### Monthly paid-company churn rate

The percentage of companies in the opening paid customer base that lost paid coverage during the month.

\[
\text{Monthly Paid Churn Rate}
=
\frac{\text{Opening paid companies that churned}}
{\text{Opening paid companies}}
\times 100
\]

### Free-plan churn

Free-plan churn measures the loss of free-plan coverage using the same opening-base approach. It is reported separately from paid churn because losing free access does not necessarily represent lost recurring revenue. A company moving from free to paid may count as free-plan churn while remaining a customer.

### Monthly Recurring Revenue (MRR)

Current MRR is calculated as the sum of the `mrr` values for paid subscriptions classified as active on the reporting date.

The dataset does not contain a billing-frequency field, so independent annual-to-monthly normalization cannot be verified. Subscription-derived MRR should not be interpreted as cash collected.

## 3. Current Monthly Recurring Revenue (MRR)

As of 19 April 2026, the business had **203 active paid subscriptions across 132 unique companies**, generating a subscription-derived MRR of **54,824.22**.

### MRR by Plan

| Plan | Active Paid Subscriptions | Active Companies* | MRR |
|---|---:|---:|---:|
| Enterprise | 53 | 50 | 39,201.00 |
| Pro | 88 | 73 | 13,221.95 |
| Starter | 62 | 53 | 2,401.27 |
| **Total** | **203** | **132 unique** | **54,824.22** |

*Company counts by plan overlap because a company may have multiple active paid plans. Therefore, the plan-level company counts should not be added together.*

Enterprise contributes the largest share of current MRR, followed by Pro and Starter.

**Data limitation:** The subscription table does not contain a billing-frequency field, so annual-to-monthly normalization cannot be independently verified. Additionally, invoice records do not cover every active paid subscription. This figure should therefore be interpreted as subscription-derived MRR, not cash collected or independently verified billed revenue.

## 4. Monthly Paid-Company Churn Trend

Monthly paid-company churn was measured over **11 complete months, from May 2025 to March 2026**. April 2026 was excluded because it was incomplete at the reporting date.

| Month | Opening Paid Companies | Churned Paid Companies | Churn Rate |
|---|---:|---:|---:|
| May 2025 | 67 | 11 | 16.42% |
| June 2025 | 73 | 10 | 13.70% |
| July 2025 | 75 | 6 | 8.00% |
| August 2025 | 87 | 9 | 10.34% |
| September 2025 | 98 | 7 | 7.14% |
| October 2025 | 102 | 9 | 8.82% |
| November 2025 | 107 | 7 | 6.54% |
| December 2025 | 120 | 8 | 6.67% |
| January 2026 | 125 | 10 | 8.00% |
| February 2026 | 130 | 10 | 7.69% |
| March 2026 | 142 | 19 | 13.38% |

Across the period, there were **106 monthly paid-company churn events across 1,126 opening-base company-month observations**, giving a pooled descriptive churn ratio of **9.41%**.

The monthly churn rate was highest in May 2025 (16.42%), then generally improved through November 2025, reaching a low of 6.54%. It remained relatively stable through February 2026 before increasing to 13.38% in March 2026.

The March increase is worth monitoring, as churned paid companies rose to 19, compared with 10 in each of the previous two months.

**Interpretation note:** The 106 figure represents monthly churn events, not necessarily 106 distinct companies. A company can contribute to the opening base and churn more than once if it later reactivates and churns again.

## 5. Free-Plan vs Paid-Plan Churn

Free-plan churn was measured using the same opening-base approach as paid-company churn, but tracking free-plan coverage separately.

| Month | Free Opening | Free Churned | Free Churn Rate | Paid Opening | Paid Churned | Paid Churn Rate |
|---|---:|---:|---:|---:|---:|---:|
| May 2025 | 5 | 0 | 0.00% | 67 | 11 | 16.42% |
| June 2025 | 13 | 2 | 15.38% | 73 | 10 | 13.70% |
| July 2025 | 11 | 2 | 18.18% | 75 | 6 | 8.00% |
| August 2025 | 11 | 1 | 9.09% | 87 | 9 | 10.34% |
| September 2025 | 10 | 0 | 0.00% | 98 | 7 | 7.14% |
| October 2025 | 14 | 0 | 0.00% | 102 | 9 | 8.82% |
| November 2025 | 16 | 1 | 6.25% | 107 | 7 | 6.54% |
| December 2025 | 18 | 1 | 5.56% | 120 | 8 | 6.67% |
| January 2026 | 21 | 2 | 9.52% | 125 | 10 | 8.00% |
| February 2026 | 22 | 2 | 9.09% | 130 | 10 | 7.69% |
| March 2026 | 24 | 4 | 16.67% | 142 | 19 | 13.38% |

Across the 11-month period, free-plan coverage recorded **15 churn events across 165 opening-base observations (9.09%)**. Paid-plan coverage recorded **106 churn events across 1,126 opening-base observations (9.41%)**.

The pooled descriptive rates are similar, but the two segments have different business implications. Paid churn directly affects recurring revenue, so it remains the primary retention metric. Free-plan churn measures the end of free coverage and does not necessarily indicate that the company has left the product; for example, a company moving from a free plan to a paid plan may count as free-plan churn while remaining a customer.

The free-plan opening base is also much smaller, ranging from 5 to 24 companies per month. Its monthly churn rate is therefore more volatile and should be interpreted cautiously.

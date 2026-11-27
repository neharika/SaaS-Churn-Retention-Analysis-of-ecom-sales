# SaaS Churn Analysis — Company Churn Definitions and Topline Results

## 1. Reporting Scope

- **Provisional reporting cutoff:** April 19, 2026
- **Data source:** `saas.legacy_subscriptions`
- **Reporting level:** Company (logo), rather than individual subscription
- **Paid plans:** Starter, Pro, Enterprise
- **Excluded plans:** Free
- **Excluded lifecycle status:** Trial
- **Paused subscriptions:** Reported separately; not treated as active paying subscriptions or automatic churn.

April 2026 is a partial reporting month, with data available through April 19.

## 2. Company-Level Churn Definition

A company is classified as potentially churned when its latest non-free, non-trial subscription record is labelled `churned` and has an end date.

The latest record is identified using:

1. `end_date DESC NULLS FIRST`
2. `start_date DESC`
3. `id DESC`

This definition avoids counting every subscription ending as company churn. A company may end one subscription while retaining another paid subscription or starting a later one.

A later trial does not count as paid reactivation. A later paused subscription is classified separately rather than automatically treated as churn.

This is a dataset-based lifecycle classification, not proof of permanent customer departure.

## 3. Latest Company Subscription Classification

Using the definition above:

| Latest subscription status | Companies |
|---|---:|
| Active | 141 |
| Paused | 7 |
| Churned | 40 |
| **Total** | **188** |

The 40 churned companies represent the provisional lifetime count of companies whose latest non-free, non-trial subscription is labelled churned.

## 4. Monthly Company Churn Methodology

The monthly opening customer base consists of distinct companies with at least one paid subscription that:

- Started on or before the first day of the month.
- Had not ended before the first day of the month.
- Was labelled `active` or `churned`.
- Was not a Free or Trial subscription.

Paused subscriptions are excluded from the opening paying-customer denominator.

The opening-base churn rate is:

\[
\text{Company Churn Rate} =
\frac{\text{Opening-base companies classified as churned in the month}}
{\text{Opening paid companies}}
\times 100
\]

The numerator uses the month of the end date of each company's latest non-free, non-trial subscription, where that latest record is labelled `churned`.

This is a retrospective company-level classification, not a fully event-based monthly churn calculation.

## 5. Monthly Company Churn Results

| Month | Opening companies | Churned companies | Churn rate |
|---|---:|---:|---:|
| Dec 2024 | 11 | 0 | 0.00% |
| Jan 2025 | 25 | 0 | 0.00% |
| Feb 2025 | 38 | 0 | 0.00% |
| Mar 2025 | 48 | 0 | 0.00% |
| Apr 2025 | 61 | 1 | 1.64% |
| May 2025 | 67 | 3 | 4.48% |
| Jun 2025 | 73 | 0 | 0.00% |
| Jul 2025 | 75 | 0 | 0.00% |
| Aug 2025 | 87 | 1 | 1.15% |
| Sep 2025 | 98 | 2 | 2.04% |
| Oct 2025 | 102 | 1 | 0.98% |
| Nov 2025 | 107 | 1 | 0.93% |
| Dec 2025 | 120 | 4 | 3.33% |
| Jan 2026 | 125 | 2 | 1.60% |
| Feb 2026 | 130 | 5 | 3.85% |
| Mar 2026 | 142 | 9 | 6.34% |
| Apr 2026* | 144 | 9 | 6.25% |

*April 2026 is partial through April 19.*

## 6. April 2026 Denominator Validation

The initial April numerator contained 11 companies. Validation showed that two were not part of the April 1 opening paid-customer base.

| Company ID | Subscription history | Finding |
|---|---|---|
| 103 | Enterprise ended March 29; Free subscription followed; Enterprise subscription started April 4 and ended April 18 | Not in April 1 opening paid base |
| 113 | Pro subscription started April 2 and ended April 7 | New paid subscription and churn within April |

Therefore:

- April opening paid companies: 144
- April opening-base churned companies: 9
- Additional within-month churn outside opening base: 2
- Corrected April opening-base churn rate: 6.25%

The two additional churn events remain relevant to the underlying churn-event analysis but are excluded from the opening-base churn numerator.

## 7. Key Observations

- Churn increased in the later months of the observed period.
- March 2026 recorded 9 churned companies, with a 6.34% opening-base churn rate.
- April 2026 recorded 9 opening-base churned companies, with a 6.25% rate through April 19.
- The April result is partial and should not be compared directly with completed months.
- Company churn and subscription churn are different measures. Multiple subscription endings can occur within one company without the company itself leaving.

## 8. Data Quality and Interpretation Limitations

1. **Inconsistent subscription statuses:** Some subscriptions labelled `active` have historical end dates. Status alone is not a reliable indicator of current activity.
2. **Paused subscriptions:** Paused records often have no end date. They are excluded from the paying-customer denominator and reported separately.
3. **Trial subscriptions:** Some trial records use paid-plan names. They are excluded from paid company churn classification.
4. **Multiple subscriptions per company:** Companies may have overlapping or sequential subscription records. Subscription-level churn must not be interpreted as company-level churn without checking the company's other subscriptions.
5. **Invoice coverage:** Invoice records do not cover every subscription. Subscription MRR should not be presented as independently verified cash collected.
6. **Partial observation period:** April 2026 ends at the provisional April 19 cutoff.
7. **Retrospective classification:** The monthly churn numerator is derived from each company's latest subscription record in the dataset. It is not a complete reconstruction of the company's paid status at every historical point in time.

## 9. Provisional Conclusion

The analysis identifies 40 companies whose latest non-free, non-trial subscription is labelled churned.

The monthly opening-base company churn rate increased during the later observed months, reaching 6.34% in March 2026 and 6.25% in April 2026 through April 19.

These findings are provisional and should be interpreted alongside the subscription lifecycle and invoice coverage limitations documented above.
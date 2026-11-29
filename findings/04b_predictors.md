# Behavioural Predictors of SaaS Churn

## 1. Objective

This analysis investigates behavioural differences between active and churned SaaS companies to identify potential indicators associated with company churn.

The analysis focuses on product engagement frequency, feature adoption, support-ticket patterns, and event recency. The objective is to identify the strongest observed behavioural signals to inform future churn-monitoring and retention analysis.

## 2. Methodology

The analysis uses company-level lifecycle classifications established in M2, based on the latest eligible paid, non-trial subscription record.

The final dataset contains **181 companies: 141 active and 40 churned**. Paused companies are excluded.

Behavioural features were calculated from 30-day observation windows:
- Churned companies: 30 calendar days immediately preceding their recorded churn date, excluding the churn date.
- Active companies: March 9–April 7, 2026.

Features include total event volume, unique event types, login activity, feature usage, API calls, exports, support-ticket counts, high/critical tickets, unresolved tickets, and days since the last event.

Group comparisons use descriptive statistics, adoption rates, and distribution visualizations.

## 3. Key Findings

### 3.1 Core Engagement Frequency

Active companies demonstrated higher average activity across all four core engagement events.

| Event | Active average per company | Churned average per company |
|---|---:|---:|
| Login | 0.688 | 0.575 |
| Feature use | 0.801 | 0.550 |
| API calls | 0.901 | 0.525 |
| Exports | 0.716 | 0.625 |

API-call activity showed the largest relative difference: active companies recorded approximately **71.6% higher average API-call activity** than churned companies.

Among companies that performed API calls, active adopters averaged 2.40 calls compared with 1.31 among churned adopters, a 45.42% frequency difference.

Feature-use activity also showed a substantial difference, with active companies averaging 0.801 events per company compared with 0.550 among churned companies.

These results suggest that engagement frequency may be more informative than simple feature adoption.

### 3.2 Support Ticket Patterns

Churned companies averaged 0.45 support tickets per company compared with 0.34 among active companies.

High/critical tickets averaged 0.38 per churned company versus 0.19 per active company. However, the median total ticket count was zero in both groups, indicating sparse ticket activity.

Unresolved ticket averages were similar (0.12 churned versus 0.11 active). Support-ticket differences therefore provide a potential supporting signal rather than a strong standalone indicator.

### 3.3 Event Adoption Patterns

Administrative events were more common among churned companies.

Settings changes had 40.00% adoption among churned companies versus 26.95% among active companies. Permission changes showed 25.00% versus 12.06%.

These differences may reflect account-management activity rather than stronger product engagement. They should be interpreted cautiously, particularly given the smaller churned sample.

### 3.4 Event Recency and Activity Volume

Median event volume was higher among churned companies (6 versus 4), while average event volume was higher among active companies (7.36 versus 6.30). High-activity active companies influenced the average.

Median feature breadth was also slightly higher among churned companies (5 versus 4).

Recency showed a median of 3 days for churned companies and 9 days for active companies. However, these values are not directly comparable because the observation windows end on different dates.

## 4. Limitations

- The churned and active observation windows are not time-matched.
- The churned sample contains only 40 companies.
- Several event categories and support-ticket measures have sparse observations.
- Comparisons are descriptive; statistical significance and predictive performance have not been established.
- Administrative event activity does not necessarily represent meaningful product engagement.
- Lifecycle classifications reflect the available subscription records and do not independently establish permanent customer departure.

## 5. Conclusion and Recommendation for M5

Core product engagement frequency is the strongest observed behavioural signal in this analysis. API-call activity shows the largest difference, followed by feature-use activity.

High/critical support tickets may provide additional context, while administrative event adoption requires further investigation.

**Recommendation for M5:** Prioritize API-call and feature-use frequency as candidate churn-monitoring indicators. Treat these as observed associations rather than validated predictors. Further validation using time-aligned observation windows and additional statistical analysis is recommended before operational use.
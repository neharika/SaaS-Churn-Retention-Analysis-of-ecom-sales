# SaaS Churn & Retention Analysis

**Author:** Neharika Mandhan
**Project Type:** Data Analytics
**Tools:** PostgreSQL · SQL · Python · Git · GitHub

## Project Overview

This project investigates paid customer retention and behavioural patterns associated with SaaS churn using PostgreSQL and analytical SQL.

Rather than following a single linear analysis, the project explores two parallel investigations using different analytical approaches:

1. **Cohort & Retention Analysis:** Examines month-end paid coverage across company signup cohorts to understand activation and retention patterns.
2. **Behavioural Predictors of Churn:** Compares product engagement and support-ticket activity around churn events against matched active-company observation windows.

The two investigations are brought together in a final synthesis to determine which finding offers the business the most actionable starting point.

## Executive Summary

Three findings emerged from the analysis:

- **Activation vs. retention:** The May 2025 cohort had 50% paid coverage at signup-month end, but 68.75% eventually became paid. Signup-based paid coverage therefore combines delayed activation and ongoing retention.
- **Support activity around churn:** High-priority support tickets averaged 0.203 per churn event compared with 0.051 among active comparators, approximately 298% higher.
- **Escalation priority:** M4, the behavioural predictor investigation, scored 16/20 against M3's 13/20 in the comparative decision framework.

Read the full [Executive Summary](findings/00_executive_summary.md).

## Final Synthesis — M4 Wins

**Recommendation: Escalate the behavioural predictor investigation to Customer Success first.**

The observed high-priority support-ticket difference provides a practical starting point for investigating customer issues through proactive account reviews and a targeted operational pilot. It should be treated as an investigation signal, not a validated churn warning indicator.

Customer Success can examine technical and billing issues associated with high-priority tickets, investigate unresolved customer problems, and measure subsequent paid customer outcomes.

The cohort investigation remains important for Product, particularly in separating delayed paid activation from genuine retention loss. However, it requires further diagnosis before selecting an appropriate intervention.

The recommendation is based on organizational fit, actionability, and speed of feedback—not proof that support activity causes churn or reliably predicts future churn.

Read the full [M5 Synthesis](findings/05_synthesis.md).

## Investigation 1 — Cohort & Retention Analysis

**Business question:** How does paid customer coverage evolve across company signup cohorts?

The analysis reconstructs continuous paid coverage periods and measures month-end paid status across signup cohorts.

Key observations include:

- December 2024 maintained 88.24% paid coverage at month 15.
- August 2025 experienced the largest observed six-month net decline, from 91.67% to 50%.
- May 2025 highlighted the distinction between initial paid activation and eventual conversion.

### Cohort Activity & Retention Heatmap

![SaaS Company Cohort Analysis - Month-End Paid Coverage](figures/cohort_heatmap.png)

Read the full [Cohort & Retention Analysis](findings/03a_cohort_retention.md).

## Investigation 2 — Behavioural Predictors of Churn

**Business question:** What behavioural differences appear around paid subscription churn events compared with active paid companies?

The investigation compared 133 eligible churn events against matched active-company observation windows using the preceding 30-day period.

The analysis examined:

- Overall product engagement and active days.
- Login, feature-use, export, and import activity.
- Collaboration and technical events.
- Total, high-priority, billing, technical, and unresolved support tickets.
- Event recency.

**Key observation:**

High-priority support tickets averaged 0.203 per churn event versus 0.051 among active comparators.

Importantly, churn-event windows showed higher average recorded engagement, challenging the assumption that declining activity consistently precedes churn.

Read the full [Behavioural Predictors Analysis](findings/04b_predictors.md).

## Comparative Synthesis

| Decision criterion | Cohort Analysis (M3) | Predictor Analysis (M4) |
|---|---:|---:|
| Effect magnitude | 4/5 | 3/5 |
| Actionability | 3/5 | 4/5 |
| Organizational fit | 4/5 | 5/5 |
| Speed of feedback | 2/5 | 4/5 |
| **Total** | **13/20** | **16/20** |

M4 was selected for first escalation because its support-ticket findings offer Customer Success a more immediate opportunity to investigate customer issues and test an operational response.

These scores represent a comparative business decision framework, not a statistical ranking or measure of predictive accuracy.

## Methodology & Limitations

- Paid coverage was reconstructed using continuous subscription intervals, consolidating overlapping and back-to-back periods.
- Cohort analysis uses the original signup cohort as its denominator, combining initial paid conversion and subsequent paid coverage.
- Churn events represent eligible ended paid coverage periods with at least 30 days of paid tenure.
- Behavioural comparisons use aligned 30-day observation windows.
- Repeated company observations can occur across churn events and comparator windows.
- Cohort sizes are relatively small, and individual company changes can materially affect percentages.
- Behavioural comparisons are descriptive and do not establish causation, statistical significance, or predictive performance.

The findings should be treated as business investigation signals rather than validated churn predictions.

## Repository Structure

```text
SaaS-Churn-Retention-Analysis-of-ecom-sales/
│
├── data/
│   ├── cohort_retention.csv
│   ├── predictor_features.csv
│   └── product_activity_retention_matrix.csv
│
├── figures/
│   ├── cohort_heatmap.png
│   ├── predictor_comparison.png
│   ├── predictor_engagement_overview.png
│   └── predictor_event_categories.png
│
├── findings/
│   ├── 00_executive_summary.md
│   ├── 01_company_churn_analysis.md
│   ├── 02_foundation.md
│   ├── 02_product_activity_retention_heatmap.png
│   ├── 03a_cohort_retention.md
│   ├── 04b_overall_engagement_comparison.csv
│   ├── 04b_predictors.md
│   └── 05_synthesis.md
│
├── notebooks/
│   ├── 02_foundation.ipynb
│   ├── 03a_cohort_retention.ipynb
│   └── 04b_predictors.ipynb
│
├── sql/
│   ├── 01_schema_exploration.sql
│   ├── 02_foundation.sql
│   ├── 03a_cohort_retention.sql
│   └── 04b_predictors.sql
│
├── .gitignore
├── requirements.txt
├── SaaS.session.sql
└── README.md
```

## Tools & Technologies

- **PostgreSQL:** Data extraction, transformation, and analytical SQL.
- **SQL:** Cohort construction, subscription coverage reconstruction, behavioural comparisons, and aggregations.
- **Python:** Data analysis and visualization.
- **Git & GitHub:** Version control and project documentation.

---

**Project takeaway:** Good analytical work does not end with identifying patterns. It ends with deciding which finding deserves organizational attention first and explaining why.

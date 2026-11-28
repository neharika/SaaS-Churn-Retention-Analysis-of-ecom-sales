# Cohort & Retention Analysis

## Objective

This analysis evaluates month-end paid coverage across company signup cohorts to understand how paid customer relationships evolve over time. The reporting cutoff is **19 April 2026**.

## Cohort Construction

The dataset contains 200 companies across 19 signup months, from October 2024 to April 2026. All companies have valid signup dates. The primary analysis includes 18 complete cohorts, from October 2024 through March 2026. April 2026 is excluded because it is a partial observation month.

The resulting cohort table contains 171 cohort-month observations.

Companies are considered paid at month-end when their reconstructed paid coverage includes the final calendar day of that month. Overlapping and back-to-back paid subscription intervals are consolidated into continuous coverage periods. Separate periods are retained when a gap occurs, allowing companies that reactivate to appear again in subsequent observations.

## Key Findings

Paid coverage varies considerably across signup cohorts.

The December 2024 cohort demonstrates relatively stable performance, with 15 of 17 companies (88.24%) maintaining paid coverage at month 15. In contrast, the August 2025 cohort experienced the largest observed six-month net decline, falling from 11 of 12 companies (91.67%) at month 0 to 6 of 12 (50.00%) at month 6. The June 2025 cohort also declined substantially, from 8 of 8 companies at month 0 to 5 of 8 at month 6.

Not all cohorts follow a continuously declining pattern. For example, the March 2025 cohort declined from 15 active-paid companies at month 0 to 11 at month 3, before recovering to 12 at month 6. Other cohorts also show increases after earlier declines. These patterns are consistent with the presence of reactivation.

The May 2025 cohort highlights the importance of separating paid activation from retention. Only 8 of its 16 companies had paid coverage at signup-month end. Three companies entered paid coverage later, while five never became paid by the reporting date. Consequently, 11 of 16 companies eventually became paid. Its low initial paid coverage therefore reflects both delayed activation and non-conversion, rather than retention alone.

## Interpretation and Limitations

The primary metric uses the original signup cohort as its denominator. It therefore combines acquisition-to-paid conversion with subsequent paid coverage.

These figures represent point-in-time month-end paid status, not uninterrupted retention. Reactivated companies can reappear in later months, making cohort percentages non-monotonic.

Cohort sizes are relatively small, so individual company changes can materially affect percentages. Newer cohorts also have shorter observation histories and should only be compared with older cohorts at equivalent month offsets.

## Most Important Observation

**Signup-based paid coverage combines acquisition conversion and ongoing paid retention. These must be measured separately to identify where the business is losing companies.**

The May 2025 cohort illustrates why this distinction matters: only half the companies had paid coverage at signup-month end, but 68.75% eventually became paid.
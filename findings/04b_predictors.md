# Behavioural Predictors of SaaS Churn

## 1. Objective

This analysis investigates behavioural differences surrounding company-level paid subscription churn events by comparing product engagement, feature activity, support-ticket patterns, and event recency against active paid companies.

The objective is to identify behavioural signals associated with churn events and recommend candidate indicators for further churn-monitoring analysis. The comparisons are descriptive and do not establish causation or predictive performance.

## 2. Methodology

### 2.1 Churn-event definition and comparison design

The analysis uses the company-level paid coverage periods reconstructed under the M2 methodology. A churn event represents the end of an eligible continuous paid coverage period, rather than a company being classified solely from its latest subscription status.

The analysis identified:

- 147 ended paid coverage periods.
- 133 eligible churn events with at least 30 days of paid tenure.
- 93 distinct companies represented among the eligible churn events.
- 121 distinct active comparator companies.
- 8,986 event-comparator pairs.

Fourteen ended periods were excluded because they did not meet the minimum 30-day paid-tenure requirement.

Each eligible churn event was compared with active paid companies whose continuous paid coverage spanned the same 30-day observation window and continued through the reporting date.

### 2.2 Observation window and behavioural features

For each churn event, the observation window covers the 30 calendar days immediately preceding the coverage end date, excluding the end date.

The same calendar window was used for its active comparators.

The analysis includes:

- **Engagement:** total events, active days, and event-type breadth.
- **Core product activity:** login, feature use, export, and import events.
- **Other activity:** collaboration and technical events.
- **Support:** total, high-priority, billing, technical, and unresolved tickets.
- **Recency:** days since the last recorded event before the observation-window end.

Churn-side metrics are measured for each event. Comparator metrics are averaged across the eligible active comparators matched to that event.

### 2.3 Interpretation

The 133 churn events are not necessarily 133 unique companies. Some companies can experience multiple paid coverage periods and subsequent churn events. Comparator companies can also appear in multiple event windows.

Consequently, the results are descriptive event-level comparisons. Repeated observations should not be interpreted as independent company-level samples.

## 3. Key Findings

### 3.1 Overall engagement

Churn events showed higher average engagement counts than their matched active comparators across all nine reported engagement measures.

| Metric | Churn events | Active comparators | Difference |
|---|---:|---:|---:|
| Total events | 6.85 | 5.56 | +23.20% |
| Active days | 5.74 | 4.90 | +17.14% |
| Event-type breadth | 4.93 | 4.27 | +15.46% |
| Login events | 0.67 | 0.45 | +48.89% |
| Feature-use events | 0.59 | 0.49 | +20.41% |
| Export events | 0.73 | 0.49 | +48.98% |
| Import events | 0.59 | 0.53 | +11.32% |
| Collaboration events | 0.82 | 0.69 | +18.84% |
| Technical events | 1.15 | 0.97 | +18.56% |

The largest relative differences were observed in export and login activity. Churn events also showed higher average total event volume, active days, and event-type breadth.

These findings do not support a simple interpretation that lower activity consistently precedes churn. Higher recorded activity may reflect different customer behaviours, including account-management or troubleshooting activity. The event categories therefore need to be interpreted separately rather than treating all activity as positive engagement.

### 3.2 Event-category comparison

The category-level comparison showed higher average counts for churn events across the six displayed categories:

| Event category | Churn events | Active comparators |
|---|---:|---:|
| Login | 0.67 | 0.45 |
| Feature use | 0.59 | 0.49 |
| Export | 0.73 | 0.49 |
| Import | 0.59 | 0.53 |
| Collaboration | 0.82 | 0.69 |
| Technical | 1.15 | 0.97 |

Export, login, and technical activity showed comparatively large differences. However, higher technical activity should not automatically be interpreted as stronger product adoption; it may also reflect integration or troubleshooting activity.

### 3.3 Support-ticket patterns

Support-ticket activity was higher around churn events across the reported ticket measures.

| Metric | Churn events | Active comparators |
|---|---:|---:|
| Total support tickets | 0.271 | 0.114 |
| High-priority tickets | 0.203 | 0.051 |
| Billing tickets | 0.060 | 0.019 |
| Technical tickets | 0.135 | 0.055 |
| Unresolved tickets | 0.293 | 0.208 |

The largest difference was observed in high-priority tickets. Technical and billing tickets were also more frequent around churn events.

Unresolved-ticket activity showed a smaller difference. Support-ticket activity may therefore provide useful additional context, particularly when investigating high-priority or technical issues.

These measures remain secondary signals because support-ticket activity is relatively sparse and the observations are repeated across event windows.

### 3.4 Event recency

| Group | Average days since last activity | Median days since last activity |
|---|---:|---:|
| Churn events | 5.71 | 4.00 |
| Active comparators | 6.95 | 6.66 |

The average and median recency values were lower for churn events, indicating that recorded activity occurred more recently on average in the churn-event windows.

This result reinforces that recency alone does not provide a straightforward warning signal in this dataset. Higher activity volume and more recent activity can coexist with an eventual churn event.

### 3.5 Overall interpretation

The corrected analysis does not identify a consistent pattern of declining engagement immediately before churn. Instead, churn-event windows show higher average activity across the measured categories.

Potential explanations include account-management activity, technical troubleshooting, increased usage before departure, or differences in the types of companies represented. The available descriptive comparisons cannot distinguish between these explanations.

## 4. Limitations

- The analysis contains 133 eligible churn events, representing 93 distinct churned companies.
- Some companies can contribute multiple churn events.
- Active comparator companies can appear in multiple event windows.
- Comparator metrics are averages across matched active companies, not independent company-level observations.
- Event counts describe recorded activity and do not necessarily measure meaningful product engagement.
- Support-ticket activity is sparse and should be interpreted as supplementary context.
- The analysis is descriptive; statistical significance, causal relationships, and predictive performance have not been established.
- The findings depend on the completeness and reliability of the available event and support-ticket records.

## 5. Conclusion and Recommendation for M5

The corrected time-aligned analysis shows higher average recorded engagement and support activity around churn events than among their matched active comparators. Export, login, and high-priority support-ticket activity show some of the largest observed differences.

Importantly, the findings do not support using lower event volume or greater event recency as standalone churn-warning indicators. Higher technical or administrative activity may also represent troubleshooting or account-management behaviour rather than healthy product adoption.

**Recommendation for M5:** Prioritize investigation of export activity, login activity, technical activity, and high-priority support tickets as candidate behavioural indicators. Do not treat these measures as validated churn predictors. Further analysis should examine event-level distributions, account context, and statistical uncertainty while accounting for repeated companies and comparator reuse before operationalizing any monitoring rules.
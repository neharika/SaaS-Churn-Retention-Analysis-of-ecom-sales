
-- ============================================================
-- M4: CHURN PREDICTOR / BEHAVIOURAL COMPARISON ANALYSIS
--
-- Cohort/event definition:
--   Ended company-level paid-coverage periods
--
-- Churn observation window:
--   30 days immediately before the coverage end date
--
-- Comparator definition:
--   Different companies with continuous paid coverage
--   from the churn window start through reporting date
--
-- Reporting cutoff: 19 April 2026
--
-- Output:
--   One row per eligible churn event
--   Churned-company metrics compared with average
--   metrics across eligible active comparators
--
-- Important:
--   This is descriptive matched-window analysis.
--   Comparator companies can appear in multiple events.
--   Companies can also have multiple churn events after
--   reactivation. Rows are not independent observations.
-- ============================================================


WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

-- ============================================================
-- 1. RECONSTRUCT VERIFIED COMPANY-LEVEL PAID COVERAGE
--    Same eligibility and coverage logic as M2/M3
-- ============================================================

paid_subscriptions AS (
    SELECT
        s.id AS subscription_id,
        s.company_id,
        s.start_date,

        LEAST(
            COALESCE(s.end_date, p.reporting_date),
            p.reporting_date
        ) AS effective_end_date,

        (
            s.status = 'active'
            AND (
                s.end_date IS NULL
                OR s.end_date >= p.reporting_date
            )
        ) AS active_at_reporting_date

    FROM saas.legacy_subscriptions s
    CROSS JOIN parameters p

    WHERE s.plan <> 'free'
      AND s.status IN ('active', 'churned')
      AND s.start_date <= p.reporting_date
),

-- 2. Identify previous maximum coverage end date
previous_coverage AS (
    SELECT
        *,

        MAX(effective_end_date) OVER (
            PARTITION BY company_id
            ORDER BY start_date, subscription_id
            ROWS BETWEEN UNBOUNDED PRECEDING
                     AND 1 PRECEDING
        ) AS previous_max_end_date

    FROM paid_subscriptions
),

-- 3. Reconstruct continuous coverage groups
coverage_groups AS (
    SELECT
        *,

        SUM(
            CASE
                WHEN previous_max_end_date IS NULL
                  OR start_date > previous_max_end_date + 1
                    THEN 1
                ELSE 0
            END
        ) OVER (
            PARTITION BY company_id
            ORDER BY start_date, subscription_id
        ) AS coverage_period_id

    FROM previous_coverage
),

-- 4. Aggregate subscription records into coverage periods
company_coverage_periods AS (
    SELECT
        company_id,
        coverage_period_id,

        MIN(start_date) AS coverage_start_date,
        MAX(effective_end_date) AS coverage_end_date,

        BOOL_OR(active_at_reporting_date)
            AS active_at_reporting_date

    FROM coverage_groups

    GROUP BY
        company_id,
        coverage_period_id
),

-- ============================================================
-- 5. IDENTIFY ELIGIBLE CHURN EVENTS
--
-- One event = one ended company-level paid-coverage period.
-- Require at least 30 days of paid tenure.
-- ============================================================

m4_eligible_churn_events AS (
    SELECT
        company_id,
        coverage_period_id,
        coverage_start_date,
        coverage_end_date,

        coverage_end_date - 30 AS window_start,
        coverage_end_date AS window_end

    FROM company_coverage_periods

    WHERE active_at_reporting_date = FALSE
      AND coverage_start_date <= coverage_end_date - 30
),

-- ============================================================
-- 6. MATCH ACTIVE COMPARATOR COMPANIES
--
-- Comparators must:
--   - Be different from the churned company
--   - Have started paid coverage by window_start
--   - Have continuous paid coverage through reporting date
--   - Be active at reporting date
--
-- Each event gets its own comparator set.
-- ============================================================

m4_event_comparator_pairs AS (
    SELECT
        churn.company_id AS churned_company_id,
        churn.coverage_start_date AS churn_period_start,
        churn.coverage_end_date AS churn_event_date,

        churn.window_start,
        churn.window_end,

        active.company_id AS comparator_company_id

    FROM m4_eligible_churn_events churn

    CROSS JOIN parameters p

    INNER JOIN company_coverage_periods active
        ON active.company_id <> churn.company_id
       AND active.coverage_start_date <= churn.window_start
       AND active.coverage_end_date >= p.reporting_date
       AND active.active_at_reporting_date = TRUE
),

-- ============================================================
-- 7. COUNT COMPARATORS PER CHURN EVENT
-- ============================================================

m4_event_match_counts AS (
    SELECT
        churned_company_id,
        churn_period_start,
        churn_event_date,
        window_start,
        window_end,

        COUNT(DISTINCT comparator_company_id)
            AS comparator_count

    FROM m4_event_comparator_pairs

    GROUP BY
        churned_company_id,
        churn_period_start,
        churn_event_date,
        window_start,
        window_end
),

-- ============================================================
-- 8. CALCULATE ENGAGEMENT FEATURES
--
-- Calculate churned-company and comparator metrics
-- independently using LATERAL aggregates.
--
-- This avoids row multiplication from joining two
-- event streams directly.
-- ============================================================

m4_pair_event_features AS (
    SELECT
        pairs.churned_company_id,
        pairs.churn_period_start,
        pairs.churn_event_date,
        pairs.window_start,
        pairs.window_end,
        pairs.comparator_company_id,

        -- Churned company engagement
        churn_events.total_events
            AS churn_total_events,

        churn_events.active_days
            AS churn_active_days,

        churn_events.event_type_breadth
            AS churn_event_type_breadth,

        churn_events.login_events
            AS churn_login_events,

        churn_events.feature_use_events
            AS churn_feature_use_events,

        churn_events.export_events
            AS churn_export_events,

        churn_events.import_events
            AS churn_import_events,

        churn_events.collaboration_events
            AS churn_collaboration_events,

        churn_events.technical_events
            AS churn_technical_events,

        churn_events.last_event_date
            AS churn_last_event_date,

        pairs.window_end - churn_events.last_event_date
            AS churn_days_since_last_event,

        -- Active comparator engagement
        comparator_events.total_events
            AS comparator_total_events,

        comparator_events.active_days
            AS comparator_active_days,

        comparator_events.event_type_breadth
            AS comparator_event_type_breadth,

        comparator_events.login_events
            AS comparator_login_events,

        comparator_events.feature_use_events
            AS comparator_feature_use_events,

        comparator_events.export_events
            AS comparator_export_events,

        comparator_events.import_events
            AS comparator_import_events,

        comparator_events.collaboration_events
            AS comparator_collaboration_events,

        comparator_events.technical_events
            AS comparator_technical_events,

        comparator_events.last_event_date
            AS comparator_last_event_date,

        pairs.window_end - comparator_events.last_event_date
            AS comparator_days_since_last_event

    FROM m4_event_comparator_pairs pairs

    -- Churned-company event aggregation
    LEFT JOIN LATERAL (
        SELECT
            COUNT(*) AS total_events,

            COUNT(DISTINCT e.event_date)
                AS active_days,

            COUNT(DISTINCT e.event_type)
                AS event_type_breadth,

            COUNT(*) FILTER (
                WHERE e.event_type = 'login'
            ) AS login_events,

            COUNT(*) FILTER (
                WHERE e.event_type = 'feature_use'
            ) AS feature_use_events,

            COUNT(*) FILTER (
                WHERE e.event_type = 'export'
            ) AS export_events,

            COUNT(*) FILTER (
                WHERE e.event_type = 'import'
            ) AS import_events,

            COUNT(*) FILTER (
                WHERE e.event_type IN (
                    'invite_user',
                    'comment_created',
                    'user_provisioned'
                )
            ) AS collaboration_events,

            COUNT(*) FILTER (
                WHERE e.event_type IN (
                    'api_call',
                    'integration_setup',
                    'data_sync',
                    'webhook_received'
                )
            ) AS technical_events,

            MAX(e.event_date) AS last_event_date

        FROM saas.legacy_events e

        WHERE e.company_id = pairs.churned_company_id
          AND e.event_date >= pairs.window_start
          AND e.event_date < pairs.window_end

    ) churn_events ON TRUE

    -- Active comparator event aggregation
    LEFT JOIN LATERAL (
        SELECT
            COUNT(*) AS total_events,

            COUNT(DISTINCT e.event_date)
                AS active_days,

            COUNT(DISTINCT e.event_type)
                AS event_type_breadth,

            COUNT(*) FILTER (
                WHERE e.event_type = 'login'
            ) AS login_events,

            COUNT(*) FILTER (
                WHERE e.event_type = 'feature_use'
            ) AS feature_use_events,

            COUNT(*) FILTER (
                WHERE e.event_type = 'export'
            ) AS export_events,

            COUNT(*) FILTER (
                WHERE e.event_type = 'import'
            ) AS import_events,

            COUNT(*) FILTER (
                WHERE e.event_type IN (
                    'invite_user',
                    'comment_created',
                    'user_provisioned'
                )
            ) AS collaboration_events,

            COUNT(*) FILTER (
                WHERE e.event_type IN (
                    'api_call',
                    'integration_setup',
                    'data_sync',
                    'webhook_received'
                )
            ) AS technical_events,

            MAX(e.event_date) AS last_event_date

        FROM saas.legacy_events e

        WHERE e.company_id = pairs.comparator_company_id
          AND e.event_date >= pairs.window_start
          AND e.event_date < pairs.window_end

    ) comparator_events ON TRUE
),

-- ============================================================
-- 9. CALCULATE SUPPORT FEATURES
--
-- Ticket creation metrics:
--   window_start <= created_at < window_end
--
-- Historical unresolved tickets:
--   Created before window_end and not resolved
--   before window_end.
--
-- Current ticket status is not used to reconstruct
-- historical unresolved status.
-- ============================================================

m4_pair_support_features AS (
    SELECT
        pairs.churned_company_id,
        pairs.churn_period_start,
        pairs.churn_event_date,
        pairs.window_start,
        pairs.window_end,
        pairs.comparator_company_id,

        -- Churned company support metrics
        churn_support.ticket_count
            AS churn_ticket_count,

        churn_support.high_priority_ticket_count
            AS churn_high_priority_tickets,

        churn_support.billing_ticket_count
            AS churn_billing_tickets,

        churn_support.technical_ticket_count
            AS churn_technical_tickets,

        churn_support.unresolved_ticket_count
            AS churn_unresolved_tickets,

        -- Active comparator support metrics
        comparator_support.ticket_count
            AS comparator_ticket_count,

        comparator_support.high_priority_ticket_count
            AS comparator_high_priority_tickets,

        comparator_support.billing_ticket_count
            AS comparator_billing_tickets,

        comparator_support.technical_ticket_count
            AS comparator_technical_tickets,

        comparator_support.unresolved_ticket_count
            AS comparator_unresolved_tickets

    FROM m4_event_comparator_pairs pairs

    -- Churned-company support aggregation
    LEFT JOIN LATERAL (
        SELECT
            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
            ) AS ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
                  AND t.priority IN ('high', 'critical')
            ) AS high_priority_ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
                  AND t.category = 'billing'
            ) AS billing_ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
                  AND t.category IN ('technical', 'bug_report')
            ) AS technical_ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at < pairs.window_end
                  AND (
                      t.resolved_at IS NULL
                      OR t.resolved_at >= pairs.window_end
                  )
            ) AS unresolved_ticket_count

        FROM saas.legacy_support_tickets t

        WHERE t.company_id = pairs.churned_company_id

    ) churn_support ON TRUE

    -- Active comparator support aggregation
    LEFT JOIN LATERAL (
        SELECT
            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
            ) AS ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
                  AND t.priority IN ('high', 'critical')
            ) AS high_priority_ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
                  AND t.category = 'billing'
            ) AS billing_ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at >= pairs.window_start
                  AND t.created_at < pairs.window_end
                  AND t.category IN ('technical', 'bug_report')
            ) AS technical_ticket_count,

            COUNT(*) FILTER (
                WHERE t.created_at < pairs.window_end
                  AND (
                      t.resolved_at IS NULL
                      OR t.resolved_at >= pairs.window_end
                  )
            ) AS unresolved_ticket_count

        FROM saas.legacy_support_tickets t

        WHERE t.company_id = pairs.comparator_company_id

    ) comparator_support ON TRUE
),

-- ============================================================
-- 10. COMBINE ENGAGEMENT AND SUPPORT FEATURES
-- ============================================================

m4_pair_combined_features AS (
    SELECT
        event_features.*,

        support_features.churn_ticket_count,
        support_features.churn_high_priority_tickets,
        support_features.churn_billing_tickets,
        support_features.churn_technical_tickets,
        support_features.churn_unresolved_tickets,

        support_features.comparator_ticket_count,
        support_features.comparator_high_priority_tickets,
        support_features.comparator_billing_tickets,
        support_features.comparator_technical_tickets,
        support_features.comparator_unresolved_tickets

    FROM m4_pair_event_features event_features

    INNER JOIN m4_pair_support_features support_features
        ON support_features.churned_company_id =
           event_features.churned_company_id

       AND support_features.churn_period_start =
           event_features.churn_period_start

       AND support_features.churn_event_date =
           event_features.churn_event_date

       AND support_features.window_start =
           event_features.window_start

       AND support_features.window_end =
           event_features.window_end

       AND support_features.comparator_company_id =
           event_features.comparator_company_id
),

-- ============================================================
-- 11. AGGREGATE TO ONE ROW PER CHURN EVENT
--
-- Churn-side values are identical across comparator rows,
-- so MAX preserves the event's value.
--
-- Comparator values are averaged across the eligible
-- comparator companies for that event.
--
-- AVG ignores NULL recency values when a comparator
-- has no observed event in the window.
-- ============================================================

m4_event_level_features AS (
    SELECT
        churned_company_id,
        churn_period_start,
        churn_event_date,
        window_start,
        window_end,

        COUNT(DISTINCT comparator_company_id)
            AS comparator_count,

        -- Churned company: engagement
        MAX(churn_total_events)
            AS churn_total_events,

        MAX(churn_active_days)
            AS churn_active_days,

        MAX(churn_event_type_breadth)
            AS churn_event_type_breadth,

        MAX(churn_login_events)
            AS churn_login_events,

        MAX(churn_feature_use_events)
            AS churn_feature_use_events,

        MAX(churn_export_events)
            AS churn_export_events,

        MAX(churn_import_events)
            AS churn_import_events,

        MAX(churn_collaboration_events)
            AS churn_collaboration_events,

        MAX(churn_technical_events)
            AS churn_technical_events,

        -- Churned company: support
        MAX(churn_ticket_count)
            AS churn_ticket_count,

        MAX(churn_high_priority_tickets)
            AS churn_high_priority_tickets,

        MAX(churn_billing_tickets)
            AS churn_billing_tickets,

        MAX(churn_technical_tickets)
            AS churn_technical_tickets,

        MAX(churn_unresolved_tickets)
            AS churn_unresolved_tickets,

        -- Churned company: recency
        MAX(churn_days_since_last_event)
            AS churn_days_since_last_event,

        -- Comparators: average engagement
        AVG(comparator_total_events)
            AS avg_comparator_total_events,

        AVG(comparator_active_days)
            AS avg_comparator_active_days,

        AVG(comparator_event_type_breadth)
            AS avg_comparator_event_type_breadth,

        AVG(comparator_login_events)
            AS avg_comparator_login_events,

        AVG(comparator_feature_use_events)
            AS avg_comparator_feature_use_events,

        AVG(comparator_export_events)
            AS avg_comparator_export_events,

        AVG(comparator_import_events)
            AS avg_comparator_import_events,

        AVG(comparator_collaboration_events)
            AS avg_comparator_collaboration_events,

        AVG(comparator_technical_events)
            AS avg_comparator_technical_events,

        -- Comparators: average support
        AVG(comparator_ticket_count)
            AS avg_comparator_ticket_count,

        AVG(comparator_high_priority_tickets)
            AS avg_comparator_high_priority_tickets,

        AVG(comparator_billing_tickets)
            AS avg_comparator_billing_tickets,

        AVG(comparator_technical_tickets)
            AS avg_comparator_technical_tickets,

        AVG(comparator_unresolved_tickets)
            AS avg_comparator_unresolved_tickets,

        -- Comparators: average recency
        AVG(comparator_days_since_last_event)
            AS avg_comparator_days_since_last_event,

        COUNT(comparator_days_since_last_event)
            AS comparator_recency_observed_count

    FROM m4_pair_combined_features

    GROUP BY
        churned_company_id,
        churn_period_start,
        churn_event_date,
        window_start,
        window_end
)

-- ============================================================
-- 12. FINAL EVENT-LEVEL PREDICTOR FEATURE EXPORT
-- ============================================================

SELECT
    -- Event identifiers and matching details
    churned_company_id,
    churn_period_start,
    churn_event_date,
    window_start,
    window_end,
    comparator_count,

    -- Churned company: engagement metrics
    churn_total_events,
    churn_active_days,
    churn_event_type_breadth,
    churn_login_events,
    churn_feature_use_events,
    churn_export_events,
    churn_import_events,
    churn_collaboration_events,
    churn_technical_events,

    -- Churned company: support metrics
    churn_ticket_count,
    churn_high_priority_tickets,
    churn_billing_tickets,
    churn_technical_tickets,
    churn_unresolved_tickets,

    -- Churned company: recency
    churn_days_since_last_event,

    -- Comparators: average engagement metrics
    avg_comparator_total_events,
    avg_comparator_active_days,
    avg_comparator_event_type_breadth,
    avg_comparator_login_events,
    avg_comparator_feature_use_events,
    avg_comparator_export_events,
    avg_comparator_import_events,
    avg_comparator_collaboration_events,
    avg_comparator_technical_events,

    -- Comparators: average support metrics
    avg_comparator_ticket_count,
    avg_comparator_high_priority_tickets,
    avg_comparator_billing_tickets,
    avg_comparator_technical_tickets,
    avg_comparator_unresolved_tickets,

    -- Comparators: recency
    avg_comparator_days_since_last_event,
    comparator_recency_observed_count

FROM m4_event_level_features

ORDER BY churn_event_date;

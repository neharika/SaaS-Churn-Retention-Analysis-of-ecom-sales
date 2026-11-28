-- ============================================================
-- 1. CURRENT MONTHLY RECURRING REVENUE (MRR)
-- Reporting cutoff: April 19, 2026
--
-- Definition:
-- Include paid subscriptions labelled 'active' that are
-- date-valid on the reporting cutoff.
-- Exclude free subscriptions.
-- ============================================================

SELECT
    COUNT(*) AS active_paid_subscriptions,
    COUNT(DISTINCT company_id) AS active_paid_companies,
    ROUND(SUM(mrr), 2) AS current_mrr
FROM saas.legacy_subscriptions
WHERE status = 'active'
  AND plan <> 'free'
  AND start_date <= DATE '2026-04-19'
  AND (
      end_date IS NULL
      OR end_date >= DATE '2026-04-19'
  );


SELECT
    plan,
    COUNT(*) AS active_paid_subscriptions,
    COUNT(DISTINCT company_id) AS active_paid_companies,
    ROUND(SUM(mrr), 2) AS plan_mrr
FROM saas.legacy_subscriptions
WHERE status = 'active'
  AND plan <> 'free'
  AND start_date <= DATE '2026-04-19'
  AND (
      end_date IS NULL
      OR end_date >= DATE '2026-04-19'
  )
GROUP BY plan
ORDER BY plan;

SELECT
    column_name,
    data_type
FROM information_schema.columns
WHERE table_schema = 'saas'
  AND table_name = 'legacy_subscriptions'
ORDER BY ordinal_position;


SELECT
    plan,
    status,
    COUNT(*) AS subscriptions,
    COUNT(DISTINCT company_id) AS companies,
    COUNT(*) FILTER (
        WHERE end_date IS NOT NULL
    ) AS subscriptions_with_end_date,
    COUNT(*) FILTER (
        WHERE cancelled_at IS NOT NULL
    ) AS subscriptions_with_cancellation_date
FROM saas.legacy_subscriptions
GROUP BY plan, status
ORDER BY plan, status;


SELECT
    plan,
    status,
    COUNT(*) AS subscriptions,

    COUNT(*) FILTER (
        WHERE start_date > DATE '2026-04-19'
    ) AS starts_after_reporting_date,

    COUNT(*) FILTER (
        WHERE end_date < DATE '2026-04-19'
    ) AS ended_before_reporting_date,

    COUNT(*) FILTER (
        WHERE end_date = DATE '2026-04-19'
    ) AS ends_on_reporting_date,

    COUNT(*) FILTER (
        WHERE end_date > DATE '2026-04-19'
    ) AS ends_after_reporting_date,

    COUNT(*) FILTER (
        WHERE end_date IS NULL
    ) AS no_end_date

FROM saas.legacy_subscriptions
GROUP BY plan, status
ORDER BY plan, status;


SELECT
    plan,

    COUNT(*) FILTER (
        WHERE status = 'active'
          AND start_date <= DATE '2026-04-19'
          AND (end_date IS NULL OR end_date >= DATE '2026-04-19')
    ) AS active_on_reporting_date,

    COUNT(*) FILTER (
        WHERE status = 'churned'
          AND end_date <= DATE '2026-04-19'
    ) AS churned_by_reporting_date,

    COUNT(*) FILTER (
        WHERE status = 'paused'
    ) AS paused,

    COUNT(*) FILTER (
        WHERE status = 'trial'
    ) AS trial

FROM saas.legacy_subscriptions
GROUP BY plan
ORDER BY plan;

-- ============================================================
-- FOUNDATION: REUSABLE SUBSCRIPTION STATE CLASSIFICATION
-- Reporting date: 19 April 2026
-- ============================================================

WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

subscription_states AS (
    SELECT
        s.id AS subscription_id,
        s.company_id,
        s.plan,
        s.start_date,
        s.end_date,
        s.mrr,
        s.status,
        s.cancelled_at,
        s.cancellation_reason,

        CASE
            WHEN s.status = 'active'
                 AND s.start_date <= p.reporting_date
                 AND (
                     s.end_date IS NULL
                     OR s.end_date >= p.reporting_date
                 )
                THEN 'active'

            WHEN s.status = 'churned'
                 AND s.end_date <= p.reporting_date
                THEN 'churned'

            WHEN s.status = 'active'
                 AND s.end_date < p.reporting_date
                THEN 'ended_before_reporting_date'

            WHEN s.status = 'paused'
                THEN 'paused'

            WHEN s.status = 'trial'
                THEN 'trial'

            ELSE 'other'
        END AS subscription_state,

        CASE
            WHEN s.plan = 'free' THEN 'free'
            ELSE 'paid'
        END AS plan_type

    FROM saas.legacy_subscriptions s
    CROSS JOIN parameters p
)

SELECT
    plan_type,
    plan,
    subscription_state,

    COUNT(*) AS subscriptions,

    COUNT(DISTINCT company_id) AS companies,

    ROUND(SUM(mrr), 2) AS total_mrr

FROM subscription_states

GROUP BY
    plan_type,
    plan,
    subscription_state

ORDER BY
    plan_type,
    plan,
    subscription_state;


-- ============================================================
-- FOUNDATION: COMPANY-LEVEL PAID SUBSCRIPTION STATUS
-- Reporting date: 19 April 2026
-- ============================================================

WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

subscription_states AS (
    SELECT
        s.id AS subscription_id,
        s.company_id,
        s.plan,
        s.start_date,
        s.end_date,
        s.status,

        CASE
            WHEN s.status = 'active'
                 AND s.start_date <= p.reporting_date
                 AND (
                     s.end_date IS NULL
                     OR s.end_date >= p.reporting_date
                 )
                THEN 'active'

            WHEN s.status = 'churned'
                 AND s.end_date <= p.reporting_date
                THEN 'churned'

            WHEN s.status = 'active'
                 AND s.end_date < p.reporting_date
                THEN 'ended_before_reporting_date'

            WHEN s.status = 'paused'
                THEN 'paused'

            WHEN s.status = 'trial'
                THEN 'trial'

            ELSE 'other'
        END AS subscription_state

    FROM saas.legacy_subscriptions s
    CROSS JOIN parameters p
    WHERE s.plan <> 'free'
),

company_status AS (
    SELECT
        company_id,

        COUNT(*) FILTER (
            WHERE subscription_state = 'active'
        ) AS active_paid_subscriptions,

        COUNT(*) FILTER (
            WHERE subscription_state = 'churned'
        ) AS churned_paid_subscriptions,

        COUNT(*) FILTER (
            WHERE subscription_state = 'paused'
        ) AS paused_paid_subscriptions,

        COUNT(*) FILTER (
            WHERE subscription_state = 'ended_before_reporting_date'
        ) AS ended_paid_subscriptions

    FROM subscription_states
    GROUP BY company_id
)

SELECT
    CASE
        WHEN active_paid_subscriptions > 0
            THEN 'active_paid_company'
        WHEN churned_paid_subscriptions > 0
            THEN 'no_active_paid_subscription_with_churn_history'
        WHEN paused_paid_subscriptions > 0
            THEN 'paused_only'
        WHEN ended_paid_subscriptions > 0
            THEN 'ended_records_only'
        ELSE 'other'
    END AS company_state,

    COUNT(*) AS companies

FROM company_status
GROUP BY 1
ORDER BY 1;


-- ============================================================
-- FOUNDATION: INSPECT COMPANY-LEVEL PAID CHURN CANDIDATES
-- Reporting date: 19 April 2026
-- ============================================================

WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

subscription_states AS (
    SELECT
        s.id AS subscription_id,
        s.company_id,
        s.plan,
        s.start_date,
        s.end_date,
        s.status,

        CASE
            WHEN s.status = 'active'
                 AND s.start_date <= p.reporting_date
                 AND (
                     s.end_date IS NULL
                     OR s.end_date >= p.reporting_date
                 )
                THEN 'active'

            WHEN s.status = 'churned'
                 AND s.end_date <= p.reporting_date
                THEN 'churned'

            WHEN s.status = 'active'
                 AND s.end_date < p.reporting_date
                THEN 'ended_before_reporting_date'

            WHEN s.status = 'paused'
                THEN 'paused'

            WHEN s.status = 'trial'
                THEN 'trial'

            ELSE 'other'
        END AS subscription_state

    FROM saas.legacy_subscriptions s
    CROSS JOIN parameters p
    WHERE s.plan <> 'free'
),

company_status AS (
    SELECT
        company_id,

        COUNT(*) FILTER (
            WHERE subscription_state = 'active'
        ) AS active_paid_subscriptions,

        COUNT(*) FILTER (
            WHERE subscription_state = 'churned'
        ) AS churned_paid_subscriptions

    FROM subscription_states
    GROUP BY company_id
),

churn_candidates AS (
    SELECT company_id
    FROM company_status
    WHERE active_paid_subscriptions = 0
      AND churned_paid_subscriptions > 0
)

SELECT
    s.company_id,
    COUNT(*) AS total_paid_subscriptions,

    COUNT(*) FILTER (
        WHERE s.subscription_state = 'churned'
    ) AS churned_subscriptions,

    MIN(s.start_date) AS first_subscription_start,
    MAX(s.start_date) AS latest_subscription_start,
    MAX(s.end_date) AS latest_subscription_end,

    STRING_AGG(
        s.plan || ': ' ||
        s.status || ' (' ||
        s.start_date::TEXT || ' to ' ||
        COALESCE(s.end_date::TEXT, 'ongoing') || ')',
        ' | '
        ORDER BY s.start_date
    ) AS subscription_history

FROM subscription_states s
JOIN churn_candidates c
    ON s.company_id = c.company_id

GROUP BY s.company_id
ORDER BY latest_subscription_end DESC;


-- ============================================================
-- FOUNDATION: RECONSTRUCT COMPANY PAID-COVERAGE PERIODS
-- Reporting date: 19 April 2026
-- ============================================================

WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

paid_subscriptions AS (
    SELECT
        s.id AS subscription_id,
        s.company_id,
        s.plan,
        s.start_date,
        s.end_date,

        LEAST(
            COALESCE(s.end_date, p.reporting_date),
            p.reporting_date
        ) AS effective_end_date,

        (
            s.end_date IS NULL
            OR s.end_date >= p.reporting_date
        ) AS active_at_reporting_date

    FROM saas.legacy_subscriptions s
    CROSS JOIN parameters p
    WHERE s.plan <> 'free'
      AND s.status IN ('active', 'churned')
      AND s.start_date <= p.reporting_date
),

previous_coverage AS (
    SELECT
        *,

        MAX(effective_end_date) OVER (
            PARTITION BY company_id
            ORDER BY start_date, subscription_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS previous_max_end_date

    FROM paid_subscriptions
),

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

company_coverage_periods AS (
    SELECT
        company_id,
        coverage_period_id,

        MIN(start_date) AS coverage_start_date,
        MAX(effective_end_date) AS coverage_end_date,

        BOOL_OR(active_at_reporting_date) AS active_at_reporting_date

    FROM coverage_groups
    GROUP BY
        company_id,
        coverage_period_id
)

SELECT
    company_id,
    coverage_period_id,
    coverage_start_date,
    coverage_end_date,
    active_at_reporting_date,

    CASE
        WHEN active_at_reporting_date
            THEN 'active_paid_coverage'
        ELSE 'paid_coverage_ended'
    END AS coverage_state

FROM company_coverage_periods

ORDER BY
    company_id,
    coverage_start_date;

-- ============================================================
-- FOUNDATION: MONTHLY PAID COMPANY CHURN RATE
-- Complete months: May 2025 - March 2026
-- Reporting cutoff: 19 April 2026
-- ============================================================

WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

months AS (
    SELECT
        generate_series(
            DATE '2025-05-01',
            DATE '2026-03-01',
            INTERVAL '1 month'
        )::DATE AS month_start
),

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

previous_coverage AS (
    SELECT
        *,

        MAX(effective_end_date) OVER (
            PARTITION BY company_id
            ORDER BY start_date, subscription_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS previous_max_end_date

    FROM paid_subscriptions
),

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

company_coverage_periods AS (
    SELECT
        company_id,
        coverage_period_id,
        MIN(start_date) AS coverage_start_date,
        MAX(effective_end_date) AS coverage_end_date,
        BOOL_OR(active_at_reporting_date) AS active_at_reporting_date

    FROM coverage_groups

    GROUP BY
        company_id,
        coverage_period_id
),

monthly_churn AS (
    SELECT
        m.month_start,

        COUNT(DISTINCT c.company_id) FILTER (
            WHERE c.coverage_start_date <= m.month_start
              AND c.coverage_end_date >= m.month_start
        ) AS opening_paid_companies,

        COUNT(DISTINCT c.company_id) FILTER (
            WHERE c.coverage_end_date >= m.month_start
              AND c.coverage_end_date < (
                  m.month_start + INTERVAL '1 month'
              )::DATE
              AND NOT c.active_at_reporting_date
        ) AS churned_paid_companies

    FROM months m
    LEFT JOIN company_coverage_periods c
        ON c.coverage_start_date <= (
            m.month_start + INTERVAL '1 month' - INTERVAL '1 day'
        )::DATE
       AND c.coverage_end_date >= m.month_start

    GROUP BY m.month_start
)

SELECT
    month_start,
    TO_CHAR(month_start, 'Mon YYYY') AS month,

    opening_paid_companies,
    churned_paid_companies,

    ROUND(
        100.0 * churned_paid_companies
        / NULLIF(opening_paid_companies, 0),
        2
    ) AS paid_company_churn_rate_pct

FROM monthly_churn
ORDER BY month_start;



WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

months AS (
    SELECT
        month_start::date AS month_start,
        (month_start + INTERVAL '1 month')::date AS next_month
    FROM generate_series(
        DATE '2025-05-01',
        DATE '2026-03-01',
        INTERVAL '1 month'
    ) AS month_start
),

subscription_coverage AS (
    SELECT
        s.id AS subscription_id,
        s.company_id,
        CASE
            WHEN s.plan = 'free' THEN 'free'
            ELSE 'paid'
        END AS plan_type,
        s.start_date,
        LEAST(
            COALESCE(s.end_date, p.reporting_date),
            p.reporting_date
        ) AS effective_end_date
    FROM saas.legacy_subscriptions s
    CROSS JOIN parameters p
    WHERE s.plan IS NOT NULL
      AND s.status IN ('active', 'churned')
      AND s.start_date <= p.reporting_date
),

previous_coverage AS (
    SELECT
        *,
        MAX(effective_end_date) OVER (
            PARTITION BY company_id, plan_type
            ORDER BY start_date, subscription_id
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ) AS previous_max_end_date
    FROM subscription_coverage
),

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
            PARTITION BY company_id, plan_type
            ORDER BY start_date, subscription_id
        ) AS coverage_period_id
    FROM previous_coverage
),

company_coverage_periods AS (
    SELECT
        company_id,
        plan_type,
        coverage_period_id,
        MIN(start_date) AS coverage_start_date,
        MAX(effective_end_date) AS coverage_end_date
    FROM coverage_groups
    GROUP BY
        company_id,
        plan_type,
        coverage_period_id
),

monthly_churn AS (
    SELECT
        m.month_start,
        c.plan_type,

        COUNT(DISTINCT c.company_id) FILTER (
            WHERE c.coverage_start_date <= m.month_start
              AND c.coverage_end_date >= m.month_start
        ) AS opening_companies,

        COUNT(DISTINCT c.company_id) FILTER (
            WHERE c.coverage_start_date <= m.month_start
              AND c.coverage_end_date >= m.month_start
              AND c.coverage_end_date < m.next_month
        ) AS churned_companies

    FROM months m
    CROSS JOIN (
        SELECT 'paid' AS plan_type
        UNION ALL
        SELECT 'free' AS plan_type
    ) plan_types
    LEFT JOIN company_coverage_periods c
        ON c.plan_type = plan_types.plan_type
       AND c.coverage_start_date <= m.month_start
       AND c.coverage_end_date >= m.month_start

    GROUP BY
        m.month_start,
        c.plan_type,
        plan_types.plan_type
)

SELECT
    month_start,
    TO_CHAR(month_start, 'Mon YYYY') AS month,
    plan_type,
    COALESCE(SUM(opening_companies), 0) AS opening_companies,
    COALESCE(SUM(churned_companies), 0) AS churned_companies,
    ROUND(
        100.0 * COALESCE(SUM(churned_companies), 0)
        / NULLIF(COALESCE(SUM(opening_companies), 0), 0),
        2
    ) AS churn_rate_pct
FROM monthly_churn
GROUP BY month_start, plan_type
ORDER BY month_start, plan_type;

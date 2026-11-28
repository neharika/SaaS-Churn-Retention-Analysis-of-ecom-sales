


-- ============================================================
-- M3: COHORT RETENTION ANALYSIS
-- Cohort definition: Original company signup month
-- Activity definition: Paid coverage at calendar month-end
-- Reporting cutoff: 19 April 2026
-- Observation window: October 2024 - March 2026
-- ============================================================

WITH parameters AS (
    SELECT DATE '2026-04-19' AS reporting_date
),

-- 1. Generate complete observation months
months AS (
    SELECT
        month_start::DATE AS month_start,

        (
            month_start
            + INTERVAL '1 month'
            - INTERVAL '1 day'
        )::DATE AS month_end

    FROM generate_series(
        DATE '2024-10-01',
        DATE '2026-03-01',
        INTERVAL '1 month'
    ) AS month_start
),

-- 2. Assign each company to its original signup cohort
company_cohorts AS (
    SELECT
        id AS company_id,
        signup_date,

        DATE_TRUNC(
            'month',
            signup_date
        )::DATE AS cohort_month

    FROM saas.legacy_companies
),

-- 3. Reuse Foundation's verified paid subscription logic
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

-- 4. Identify previous maximum coverage end date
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

-- 5. Reconstruct continuous coverage groups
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

-- 6. Aggregate into company-level coverage periods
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

-- 7. Identify companies that ever entered paid service
first_paid_coverage AS (
    SELECT
        company_id,
        MIN(coverage_start_date) AS first_paid_date

    FROM company_coverage_periods

    GROUP BY company_id
),

-- 8. Calculate original cohort sizes and paid activation
cohort_sizes AS (
    SELECT
        c.cohort_month,

        COUNT(DISTINCT c.company_id) AS cohort_size,

        COUNT(DISTINCT f.company_id)
            AS ever_paid_companies

    FROM company_cohorts c

    LEFT JOIN first_paid_coverage f
        ON c.company_id = f.company_id

    GROUP BY c.cohort_month
),

-- 9. Build the cohort-month observation grid
cohort_month_grid AS (
    SELECT
        cs.cohort_month,
        m.month_start,
        m.month_end,

        (
            (
                EXTRACT(YEAR FROM m.month_start)
                - EXTRACT(YEAR FROM cs.cohort_month)
            ) * 12
            +
            (
                EXTRACT(MONTH FROM m.month_start)
                - EXTRACT(MONTH FROM cs.cohort_month)
            )
        )::INTEGER AS month_offset,

        cs.cohort_size,
        cs.ever_paid_companies

    FROM cohort_sizes cs

    INNER JOIN months m
        ON m.month_start >= cs.cohort_month
),

-- 10. Count distinct companies with paid coverage
--     at each calendar month-end
cohort_retention AS (
    SELECT
        g.cohort_month,
        g.month_start,
        g.month_end,
        g.month_offset,

        g.cohort_size,
        g.ever_paid_companies,

        COUNT(DISTINCT c.company_id) FILTER (
            WHERE cp.company_id IS NOT NULL
        ) AS active_paid_companies

    FROM cohort_month_grid g

    INNER JOIN company_cohorts c
        ON c.cohort_month = g.cohort_month

    LEFT JOIN company_coverage_periods cp
        ON cp.company_id = c.company_id
       AND cp.coverage_start_date <= g.month_end
       AND cp.coverage_end_date >= g.month_end

    GROUP BY
        g.cohort_month,
        g.month_start,
        g.month_end,
        g.month_offset,
        g.cohort_size,
        g.ever_paid_companies
)

-- 11. Calculate retention percentages
SELECT
    TO_CHAR(cohort_month, 'YYYY-MM') AS cohort_month,

    month_offset,

    TO_CHAR(month_start, 'YYYY-MM') AS observation_month,

    cohort_size,
    ever_paid_companies,
    active_paid_companies,

    ROUND(
        100.0 * active_paid_companies
        / NULLIF(cohort_size, 0),
        2
    ) AS signup_cohort_paid_pct,

    ROUND(
        100.0 * active_paid_companies
        / NULLIF(ever_paid_companies, 0),
        2
    ) AS eventual_paid_cohort_pct

FROM cohort_retention

ORDER BY
    cohort_month,
    month_offset;


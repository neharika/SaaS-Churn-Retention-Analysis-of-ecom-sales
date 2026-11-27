
--Verify database connection
SELECT
    current_database() AS database_name,
    current_user AS connected_user,
    current_schema() AS current_schema,
    version();


-- List all tables in the SaaS schema
SELECT
    table_schema,
    table_name
FROM information_schema.tables
WHERE table_schema = 'saas'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;


—- Check for SaaS tables across all schemas
SELECT
    table_schema,
    table_name
FROM information_schema.tables
WHERE table_type = 'BASE TABLE'
ORDER BY table_schema, table_name;


— Inspect columns of the five legacy tables


SELECT
    table_name,
    ordinal_position,
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema = 'saas'
  AND table_name IN (
      'legacy_companies',
      'legacy_subscriptions',
      'legacy_events',
      'legacy_invoices',
      'legacy_support_tickets'
  )
ORDER BY
    table_name,
    ordinal_position;


-- Get Row Counts

SELECT 'legacy_companies' AS table_name, COUNT(*) AS row_count
FROM saas.legacy_companies

UNION ALL

SELECT 'legacy_subscriptions', COUNT(*)
FROM saas.legacy_subscriptions

UNION ALL

SELECT 'legacy_events', COUNT(*)
FROM saas.legacy_events

UNION ALL

SELECT 'legacy_invoices', COUNT(*)
FROM saas.legacy_invoices

UNION ALL

SELECT 'legacy_support_tickets', COUNT(*)
FROM saas.legacy_support_tickets;


-- Subscription statuses
SELECT
    status,
    COUNT(*) AS subscription_count
FROM saas.legacy_subscriptions
GROUP BY status
ORDER BY subscription_count DESC;


--Plans and MRR
SELECT
    plan,
    COUNT(*) AS subscription_count,
    ROUND(MIN(mrr), 2) AS min_mrr,
    ROUND(AVG(mrr), 2) AS avg_mrr,
    ROUND(MAX(mrr), 2) AS max_mrr,
    ROUND(SUM(mrr), 2) AS total_mrr
FROM saas.legacy_subscriptions
GROUP BY plan
ORDER BY total_mrr DESC;


--Subscription date coverage
SELECT
    MIN(start_date) AS earliest_start_date,
    MAX(start_date) AS latest_start_date,
    MIN(end_date) AS earliest_end_date,
    MAX(end_date) AS latest_end_date,
    MIN(cancelled_at) AS earliest_cancellation,
    MAX(cancelled_at) AS latest_cancellation
FROM saas.legacy_subscriptions;


--Billing and lifecycle combinations
SELECT
    status,
    COUNT(*) AS total_subscriptions,
    COUNT(end_date) AS with_end_date,
    COUNT(cancelled_at) AS with_cancelled_at,
    COUNT(cancellation_reason) AS with_cancellation_reason
FROM saas.legacy_subscriptions
GROUP BY status
ORDER BY total_subscriptions DESC;


--Plan × status breakdown
SELECT
    plan,
    status,
    COUNT(*) AS subscription_count,
    COUNT(*) FILTER (WHERE mrr = 0) AS zero_mrr_count,
    ROUND(SUM(mrr), 2) AS total_mrr,
    ROUND(AVG(mrr), 2) AS avg_mrr
FROM saas.legacy_subscriptions
GROUP BY plan, status
ORDER BY plan, status;

--Investigate active subscriptions with end dates
SELECT
    CASE
        WHEN end_date IS NULL THEN 'No end date'
        WHEN end_date < CURRENT_DATE THEN 'End date in past'
        WHEN end_date = CURRENT_DATE THEN 'Ends today'
        ELSE 'End date in future'
    END AS end_date_category,
    COUNT(*) AS subscription_count,
    ROUND(SUM(mrr), 2) AS total_mrr
FROM saas.legacy_subscriptions
WHERE status = 'active'
GROUP BY 1
ORDER BY 1;


--Compare churn dates
SELECT
    COUNT(*) AS churned_subscriptions,
    COUNT(*) FILTER (
        WHERE cancelled_at IS NOT NULL
    ) AS with_cancellation_timestamp,
    COUNT(*) FILTER (
        WHERE end_date = cancelled_at::date
    ) AS matching_dates,
    COUNT(*) FILTER (
        WHERE cancelled_at::date < end_date
    ) AS cancellation_before_end,
    COUNT(*) FILTER (
        WHERE cancelled_at::date > end_date
    ) AS cancellation_after_end
FROM saas.legacy_subscriptions
WHERE status = 'churned';


--Monthly churned subscriptions
SELECT
    DATE_TRUNC('month', end_date)::date AS churn_month,
    plan,
    COUNT(*) AS churned_subscriptions,
    COUNT(DISTINCT company_id) AS churned_companies,
    ROUND(SUM(mrr), 2) AS lost_mrr
FROM saas.legacy_subscriptions
WHERE status = 'churned'
  AND end_date IS NOT NULL
GROUP BY 1, 2
ORDER BY 1, 2;


--Inspect active subscriptions with historical end dates
SELECT
    id AS subscription_id,
    company_id,
    plan,
    start_date,
    end_date,
    mrr,
    status
FROM saas.legacy_subscriptions
WHERE status = 'active'
  AND end_date < CURRENT_DATE
ORDER BY end_date;


--Check companies with multiple subscriptions
SELECT
    company_id,
    COUNT(*) AS subscription_count,
    COUNT(*) FILTER (
        WHERE status = 'active'
    ) AS active_count,
    COUNT(*) FILTER (
        WHERE status = 'churned'
    ) AS churned_count,
    COUNT(*) FILTER (
        WHERE plan <> 'free'
    ) AS paid_subscription_count
FROM saas.legacy_subscriptions
GROUP BY company_id
HAVING COUNT(*) > 1
ORDER BY subscription_count DESC;


--Inspect company-level subscription history
SELECT
    company_id,
    id AS subscription_id,
    plan,
    status,
    start_date,
    end_date,
    mrr
FROM saas.legacy_subscriptions
WHERE company_id IN (
    SELECT company_id
    FROM saas.legacy_subscriptions
    GROUP BY company_id
    HAVING COUNT(*) > 1
)
ORDER BY company_id, start_date;

--Establish the dataset's actual reporting cutoff
SELECT
    'companies' AS source,
    MAX(signup_date) AS latest_date
FROM saas.legacy_companies

UNION ALL

SELECT 'subscriptions', MAX(end_date)
FROM saas.legacy_subscriptions

UNION ALL

SELECT 'events', MAX(event_date)
FROM saas.legacy_events

UNION ALL

SELECT 'invoices', MAX(issued_date)
FROM saas.legacy_invoices

UNION ALL

SELECT 'support_tickets', MAX(created_at)::date
FROM saas.legacy_support_tickets;


--Check overlapping subscriptions
SELECT
    a.company_id,
    a.id AS subscription_1,
    a.plan AS plan_1,
    b.id AS subscription_2,
    b.plan AS plan_2,
    a.start_date AS start_1,
    a.end_date AS end_1,
    b.start_date AS start_2,
    b.end_date AS end_2
FROM saas.legacy_subscriptions a
JOIN saas.legacy_subscriptions b
    ON a.company_id = b.company_id
   AND a.id < b.id
   AND a.start_date <= COALESCE(b.end_date, 'infinity'::date)
   AND b.start_date <= COALESCE(a.end_date, 'infinity'::date)
ORDER BY a.company_id;

--Calculate the provisional active population
--Using April 19, 2026 as our provisional reporting date:
WITH active_subscriptions AS (
    SELECT *
    FROM saas.legacy_subscriptions
    WHERE start_date <= DATE '2026-04-19'
      AND (
          end_date IS NULL
          OR end_date >= DATE '2026-04-19'
      )
)
SELECT
    plan,
    COUNT(*) AS subscriptions,
    COUNT(DISTINCT company_id) AS companies,
    ROUND(SUM(mrr), 2) AS mrr
FROM active_subscriptions
GROUP BY plan
ORDER BY mrr DESC;


--Active MRR at the reporting cutoff
SELECT
    plan,
    COUNT(*) AS subscriptions,
    COUNT(DISTINCT company_id) AS companies,
    ROUND(SUM(mrr), 2) AS mrr
FROM saas.legacy_subscriptions
WHERE status = 'active'
  AND start_date <= DATE '2026-04-19'
  AND (end_date IS NULL OR end_date >= DATE '2026-04-19')
GROUP BY plan
ORDER BY mrr DESC;


SELECT
    a.company_id,
    a.id AS subscription_1,
    a.plan AS plan_1,
    b.id AS subscription_2,
    b.plan AS plan_2,
    a.start_date AS start_1,
    a.end_date AS end_1,
    b.start_date AS start_2,
    b.end_date AS end_2
FROM saas.legacy_subscriptions a
JOIN saas.legacy_subscriptions b
    ON a.company_id = b.company_id
   AND a.id < b.id
   AND a.start_date <= COALESCE(b.end_date, 'infinity'::date)
   AND b.start_date <= COALESCE(a.end_date, 'infinity'::date)
ORDER BY a.company_id, a.start_date;


SELECT
    company_id,
    COUNT(*) AS paid_subscriptions,
    STRING_AGG(
        'ID=' || id ||
        ', Plan=' || plan ||
        ', MRR=' || mrr::text ||
        ', Start=' || start_date::text ||
        ', End=' || COALESCE(end_date::text, 'Open'),
        E'\n'
        ORDER BY start_date
    ) AS subscription_details,
    ROUND(SUM(mrr), 2) AS company_mrr
FROM saas.legacy_subscriptions
WHERE status = 'active'
  AND plan <> 'free'
  AND start_date <= DATE '2026-04-19'
  AND (end_date IS NULL OR end_date >= DATE '2026-04-19')
GROUP BY company_id
HAVING COUNT(*) > 1
ORDER BY paid_subscriptions DESC, company_id;


WITH active_paid_subscriptions AS (
    SELECT
        id AS subscription_id,
        company_id,
        plan,
        start_date,
        end_date,
        mrr
    FROM saas.legacy_subscriptions
    WHERE status = 'active'
      AND plan <> 'free'
      AND start_date <= DATE '2026-04-19'
      AND (end_date IS NULL OR end_date >= DATE '2026-04-19')
),
invoice_summary AS (
    SELECT
        subscription_id,
        COUNT(*) AS invoice_count,
        COUNT(*) FILTER (
            WHERE status = 'paid'
        ) AS paid_invoice_count,
        ROUND(
            SUM(amount) FILTER (WHERE status = 'paid'),
            2
        ) AS total_paid_amount,
        MIN(issued_date) AS first_invoice_date,
        MAX(issued_date) AS latest_invoice_date
    FROM saas.legacy_invoices
    GROUP BY subscription_id
)
SELECT
    s.company_id,
    s.subscription_id,
    s.plan,
    s.start_date,
    s.mrr,
    COALESCE(i.invoice_count, 0) AS invoice_count,
    COALESCE(i.paid_invoice_count, 0) AS paid_invoice_count,
    COALESCE(i.total_paid_amount, 0) AS total_paid_amount,
    i.first_invoice_date,
    i.latest_invoice_date
FROM active_paid_subscriptions s
LEFT JOIN invoice_summary i
    ON s.subscription_id = i.subscription_id
WHERE s.company_id IN (
    SELECT company_id
    FROM active_paid_subscriptions
    GROUP BY company_id
    HAVING COUNT(*) > 1
)
ORDER BY s.company_id, s.start_date;


WITH active_paid_subscriptions AS (
    SELECT
        id AS subscription_id,
        company_id,
        plan,
        mrr
    FROM saas.legacy_subscriptions
    WHERE status = 'active'
      AND plan <> 'free'
      AND start_date <= DATE '2026-04-19'
      AND (end_date IS NULL OR end_date >= DATE '2026-04-19')
),
invoice_summary AS (
    SELECT
        subscription_id,
        COUNT(*) AS invoice_count,
        COUNT(*) FILTER (
            WHERE status = 'paid'
        ) AS paid_invoice_count,
        MAX(issued_date) AS latest_invoice_date
    FROM saas.legacy_invoices
    GROUP BY subscription_id
),
classified AS (
    SELECT
        s.*,
        COALESCE(i.invoice_count, 0) AS invoice_count,
        COALESCE(i.paid_invoice_count, 0) AS paid_invoice_count,
        i.latest_invoice_date,
        CASE
            WHEN i.subscription_id IS NULL
                THEN 'No invoices'
            WHEN i.paid_invoice_count = 0
                THEN 'Invoices but none paid'
            WHEN i.latest_invoice_date >= DATE '2026-03-01'
                THEN 'Paid invoices, recent billing'
            ELSE 'Paid invoices, older billing'
        END AS invoice_category
    FROM active_paid_subscriptions s
    LEFT JOIN invoice_summary i
        ON s.subscription_id = i.subscription_id
)
SELECT
    invoice_category,
    COUNT(*) AS subscriptions,
    COUNT(DISTINCT company_id) AS companies,
    ROUND(SUM(mrr), 2) AS mrr
FROM classified
GROUP BY invoice_category
ORDER BY mrr DESC;


WITH active_paid_subscriptions AS (
    SELECT
        id AS subscription_id,
        company_id,
        plan,
        start_date,
        mrr
    FROM saas.legacy_subscriptions
    WHERE status = 'active'
      AND plan <> 'free'
      AND start_date <= DATE '2026-04-19'
      AND (end_date IS NULL OR end_date >= DATE '2026-04-19')
),
subscriptions_without_invoices AS (
    SELECT s.*
    FROM active_paid_subscriptions s
    LEFT JOIN saas.legacy_invoices i
        ON s.subscription_id = i.subscription_id
    WHERE i.subscription_id IS NULL
)
SELECT
    plan,
    DATE_TRUNC('month', start_date)::date AS start_month,
    COUNT(*) AS subscriptions,
    COUNT(DISTINCT company_id) AS companies,
    ROUND(SUM(mrr), 2) AS mrr
FROM subscriptions_without_invoices
GROUP BY plan, DATE_TRUNC('month', start_date)
ORDER BY start_month, plan;


SELECT
    s.status,
    s.plan,
    COUNT(*) AS subscriptions,
    COUNT(*) FILTER (
        WHERE i.subscription_id IS NOT NULL
    ) AS subscriptions_with_invoices,
    COUNT(*) FILTER (
        WHERE i.subscription_id IS NULL
    ) AS subscriptions_without_invoices,
    ROUND(SUM(s.mrr), 2) AS total_subscription_mrr
FROM saas.legacy_subscriptions s
LEFT JOIN (
    SELECT DISTINCT subscription_id
    FROM saas.legacy_invoices
    WHERE subscription_id IS NOT NULL
) i
    ON s.id = i.subscription_id
GROUP BY s.status, s.plan
ORDER BY s.status, s.plan;


SELECT
    status,
    plan,
    COUNT(*) AS subscriptions,
    COUNT(DISTINCT company_id) AS companies,
    ROUND(SUM(mrr), 2) AS mrr
FROM saas.legacy_subscriptions
WHERE start_date <= DATE '2026-04-19'
  AND (end_date IS NULL OR end_date >= DATE '2026-04-19')
GROUP BY status, plan
ORDER BY status, plan;


WITH churned_paid AS (
    SELECT
        id AS subscription_id,
        company_id,
        plan,
        end_date
    FROM saas.legacy_subscriptions
    WHERE status = 'churned'
      AND plan <> 'free'
      AND end_date IS NOT NULL
),
churn_context AS (
    SELECT
        c.*,
        COUNT(*) FILTER (
            WHERE other.id IS NOT NULL
        ) AS other_paid_subscriptions_at_end
    FROM churned_paid c
    LEFT JOIN saas.legacy_subscriptions other
        ON other.company_id = c.company_id
       AND other.id <> c.subscription_id
       AND other.plan <> 'free'
       AND other.start_date <= c.end_date
       AND (
           other.end_date IS NULL
           OR other.end_date >= c.end_date
       )
    GROUP BY
        c.subscription_id,
        c.company_id,
        c.plan,
        c.end_date
)
SELECT
    CASE
        WHEN other_paid_subscriptions_at_end > 0
            THEN 'Other paid subscription existed'
        ELSE 'No other paid subscription existed'
    END AS churn_context,
    COUNT(*) AS churned_subscriptions,
    COUNT(DISTINCT company_id) AS companies
FROM churn_context
GROUP BY 1
ORDER BY 1;


WITH churned_paid AS (
    SELECT
        id AS subscription_id,
        company_id,
        plan,
        end_date
    FROM saas.legacy_subscriptions
    WHERE status = 'churned'
      AND plan <> 'free'
      AND end_date IS NOT NULL
),
potential_company_churn AS (
    SELECT c.*
    FROM churned_paid c
    WHERE NOT EXISTS (
        SELECT 1
        FROM saas.legacy_subscriptions other
        WHERE other.company_id = c.company_id
          AND other.id <> c.subscription_id
          AND other.plan <> 'free'
          AND other.start_date <= c.end_date
          AND (
              other.end_date IS NULL
              OR other.end_date >= c.end_date
          )
    )
)
SELECT
    CASE
        WHEN EXISTS (
            SELECT 1
            FROM saas.legacy_subscriptions later
            WHERE later.company_id = c.company_id
              AND later.plan <> 'free'
              AND later.start_date > c.end_date
        )
        THEN 'Later paid subscription exists'
        ELSE 'No later paid subscription found'
    END AS reactivation_status,
    COUNT(*) AS churn_events,
    COUNT(DISTINCT c.company_id) AS companies
FROM potential_company_churn c
GROUP BY 1
ORDER BY 1;


WITH paid_subscriptions AS (
    SELECT
        id,
        company_id,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
),
company_last_end AS (
    SELECT
        company_id,
        MAX(end_date) AS last_paid_end_date
    FROM paid_subscriptions
    GROUP BY company_id
    HAVING COUNT(*) FILTER (WHERE end_date IS NULL) = 0
),
potential_company_churn AS (
    SELECT
        company_id,
        last_paid_end_date
    FROM company_last_end
    WHERE last_paid_end_date <= DATE '2026-04-19'
      AND NOT EXISTS (
          SELECT 1
          FROM paid_subscriptions p
          WHERE p.company_id = company_last_end.company_id
            AND p.start_date > company_last_end.last_paid_end_date
      )
)
SELECT
    DATE_TRUNC('month', last_paid_end_date)::date AS churn_month,
    COUNT(*) AS potential_churned_companies
FROM potential_company_churn
GROUP BY 1
ORDER BY 1;



WITH paid_subscriptions AS (
    SELECT
        id,
        company_id,
        plan,
        status,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
),
company_last_end AS (
    SELECT
        company_id,
        MAX(end_date) AS last_paid_end_date
    FROM paid_subscriptions
    GROUP BY company_id
    HAVING COUNT(*) FILTER (WHERE end_date IS NULL) = 0
),
potential_company_churn AS (
    SELECT
        c.company_id,
        c.last_paid_end_date
    FROM company_last_end c
    WHERE c.last_paid_end_date <= DATE '2026-04-19'
      AND NOT EXISTS (
          SELECT 1
          FROM paid_subscriptions p
          WHERE p.company_id = c.company_id
            AND p.start_date > c.last_paid_end_date
      )
),
final_subscription AS (
    SELECT
        p.*,
        ROW_NUMBER() OVER (
            PARTITION BY p.company_id
            ORDER BY p.end_date DESC, p.start_date DESC, p.id DESC
        ) AS rn
    FROM paid_subscriptions p
    JOIN potential_company_churn c
      ON p.company_id = c.company_id
     AND p.end_date = c.last_paid_end_date
)
SELECT
    f.status,
    f.plan,
    COUNT(*) AS companies,
    MIN(f.end_date) AS earliest_end_date,
    MAX(f.end_date) AS latest_end_date
FROM final_subscription f
WHERE f.rn = 1
GROUP BY f.status, f.plan
ORDER BY f.status, f.plan;



WITH paid_subscriptions AS (
    SELECT
        id,
        company_id,
        plan,
        status,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
),
ranked_subscriptions AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY company_id
            ORDER BY
                end_date DESC NULLS FIRST,
                start_date DESC,
                id DESC
        ) AS rn
    FROM paid_subscriptions
),
potential_company_churn AS (
    SELECT
        r.company_id,
        r.end_date AS churn_date
    FROM ranked_subscriptions r
    WHERE r.rn = 1
      AND r.status = 'churned'
      AND r.end_date IS NOT NULL
      AND r.end_date <= DATE '2026-04-19'
)
SELECT
    DATE_TRUNC('month', churn_date)::date AS churn_month,
    COUNT(*) AS potential_churned_companies
FROM potential_company_churn
GROUP BY 1
ORDER BY 1;


WITH months AS (
    SELECT
        generate_series(
            DATE '2024-12-01',
            DATE '2026-04-01',
            INTERVAL '1 month'
        )::date AS month_start
),
paid_subscriptions AS (
    SELECT
        id,
        company_id,
        plan,
        status,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
      AND status IN ('active', 'churned')
),
ranked_subscriptions AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY company_id
            ORDER BY
                end_date DESC NULLS FIRST,
                start_date DESC,
                id DESC
        ) AS rn
    FROM paid_subscriptions
),
company_churn AS (
    SELECT
        r.company_id,
        r.end_date AS churn_date
    FROM ranked_subscriptions r
    WHERE r.rn = 1
      AND r.status = 'churned'
      AND r.end_date IS NOT NULL
      AND r.end_date <= DATE '2026-04-19'
      AND NOT EXISTS (
          SELECT 1
          FROM paid_subscriptions p
          WHERE p.company_id = r.company_id
            AND p.start_date > r.end_date
      )
),
monthly_denominator AS (
    SELECT
        m.month_start,
        COUNT(DISTINCT s.company_id) AS starting_paid_companies
    FROM months m
    LEFT JOIN paid_subscriptions s
        ON s.start_date <= m.month_start
       AND (s.end_date IS NULL OR s.end_date >= m.month_start)
    GROUP BY m.month_start
),
monthly_numerator AS (
    SELECT
        m.month_start,
        COUNT(DISTINCT c.company_id) AS churned_companies
    FROM months m
    LEFT JOIN company_churn c
        ON c.churn_date >= m.month_start
       AND c.churn_date < m.month_start + INTERVAL '1 month'
    GROUP BY m.month_start
)
SELECT
    d.month_start,
    d.starting_paid_companies,
    n.churned_companies,
    ROUND(
        100.0 * n.churned_companies
        / NULLIF(d.starting_paid_companies, 0),
        2
    ) AS monthly_company_churn_rate_pct
FROM monthly_denominator d
JOIN monthly_numerator n
    ON d.month_start = n.month_start
ORDER BY d.month_start;



WITH all_paid AS (
    SELECT *
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
),
active_or_churned AS (
    SELECT *
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
      AND status IN ('active', 'churned')
),
all_paid_final AS (
    SELECT DISTINCT ON (company_id)
        company_id,
        id AS subscription_id,
        status,
        plan,
        start_date,
        end_date
    FROM all_paid
    ORDER BY company_id, end_date DESC NULLS FIRST,
             start_date DESC, id DESC
),
filtered_final AS (
    SELECT DISTINCT ON (company_id)
        company_id,
        id AS subscription_id,
        status,
        plan,
        start_date,
        end_date
    FROM active_or_churned
    ORDER BY company_id, end_date DESC NULLS FIRST,
             start_date DESC, id DESC
)
SELECT
    a.company_id,
    a.subscription_id AS all_paid_subscription_id,
    a.status AS all_paid_status,
    a.plan AS all_paid_plan,
    a.end_date AS all_paid_end_date,
    f.subscription_id AS filtered_subscription_id,
    f.status AS filtered_status,
    f.plan AS filtered_plan,
    f.end_date AS filtered_end_date
FROM all_paid_final a
JOIN filtered_final f
    ON a.company_id = f.company_id
WHERE a.subscription_id <> f.subscription_id
ORDER BY a.company_id;


SELECT
    s.company_id,
    c.name AS company_name,
    s.id AS subscription_id,
    s.plan,
    s.status,
    s.start_date,
    s.end_date,
    s.mrr,
    s.cancelled_at,
    s.cancellation_reason
FROM saas.legacy_subscriptions s
LEFT JOIN saas.legacy_companies c
    ON s.company_id = c.id
WHERE s.company_id IN (11, 22, 33, 72, 73, 117, 152, 195)
ORDER BY
    s.company_id,
    s.start_date,
    s.id;



WITH paid_subscriptions AS (
    SELECT
        company_id,
        id,
        plan,
        status,
        start_date,
        end_date,
        mrr
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY company_id
            ORDER BY
                end_date DESC NULLS FIRST,
                start_date DESC,
                id DESC
        ) AS rn
    FROM paid_subscriptions
)
SELECT
    company_id,
    id AS latest_paid_subscription_id,
    plan,
    status,
    start_date,
    end_date,
    mrr
FROM ranked
WHERE rn = 1
  AND status = 'churned'
ORDER BY end_date;


WITH subscription_populations AS (
    SELECT
        'all_non_free' AS definition,
        company_id,
        id,
        status,
        plan,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'

    UNION ALL

    SELECT
        'exclude_trials',
        company_id,
        id,
        status,
        plan,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
      AND status <> 'trial'

    UNION ALL

    SELECT
        'active_or_churned',
        company_id,
        id,
        status,
        plan,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
      AND status IN ('active', 'churned')
),
latest AS (
    SELECT DISTINCT ON (definition, company_id)
        definition,
        company_id,
        status,
        id,
        end_date
    FROM subscription_populations
    ORDER BY
        definition,
        company_id,
        end_date DESC NULLS FIRST,
        start_date DESC,
        id DESC
)
SELECT
    definition,
    COUNT(*) AS companies,
    COUNT(*) FILTER (WHERE status = 'churned') AS churned_companies,
    COUNT(*) FILTER (WHERE status = 'paused') AS paused_companies,
    COUNT(*) FILTER (WHERE status = 'active') AS active_companies
FROM latest
GROUP BY definition
ORDER BY definition;


WITH paid_subscriptions AS (
    SELECT
        company_id,
        id,
        plan,
        status,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
      AND status <> 'trial'
),
latest_company_status AS (
    SELECT DISTINCT ON (company_id)
        company_id,
        status,
        end_date
    FROM paid_subscriptions
    ORDER BY
        company_id,
        end_date DESC NULLS FIRST,
        start_date DESC,
        id DESC
),
months AS (
    SELECT
        generate_series(
            DATE '2024-12-01',
            DATE '2026-04-01',
            INTERVAL '1 month'
        )::date AS month_start
),
monthly_denominator AS (
    SELECT
        m.month_start,
        COUNT(DISTINCT s.company_id) AS starting_companies
    FROM months m
    LEFT JOIN saas.legacy_subscriptions s
        ON s.plan <> 'free'
       AND s.status IN ('active', 'churned')
       AND s.start_date <= m.month_start
       AND (s.end_date IS NULL OR s.end_date >= m.month_start)
    GROUP BY m.month_start
),
monthly_churn AS (
    SELECT
        DATE_TRUNC('month', l.end_date)::date AS churn_month,
        COUNT(*) AS churned_companies
    FROM latest_company_status l
    WHERE l.status = 'churned'
      AND l.end_date IS NOT NULL
    GROUP BY 1
)
SELECT
    d.month_start,
    d.starting_companies,
    COALESCE(c.churned_companies, 0) AS churned_companies,
    ROUND(
        100.0 * COALESCE(c.churned_companies, 0)
        / NULLIF(d.starting_companies, 0),
        2
    ) AS company_churn_rate_pct
FROM monthly_denominator d
LEFT JOIN monthly_churn c
    ON c.churn_month = d.month_start
ORDER BY d.month_start;



WITH paid_subscriptions AS (
    SELECT
        company_id,
        id,
        plan,
        status,
        start_date,
        end_date
    FROM saas.legacy_subscriptions
    WHERE plan <> 'free'
      AND status <> 'trial'
),
latest_company_status AS (
    SELECT DISTINCT ON (company_id)
        company_id,
        id AS subscription_id,
        status,
        start_date,
        end_date
    FROM paid_subscriptions
    ORDER BY
        company_id,
        end_date DESC NULLS FIRST,
        start_date DESC,
        id DESC
),
months AS (
    SELECT
        generate_series(
            DATE '2024-12-01',
            DATE '2026-04-01',
            INTERVAL '1 month'
        )::date AS month_start
),
opening_customers AS (
    SELECT DISTINCT
        m.month_start,
        s.company_id
    FROM months m
    JOIN saas.legacy_subscriptions s
        ON s.plan <> 'free'
       AND s.status IN ('active', 'churned')
       AND s.start_date <= m.month_start
       AND (s.end_date IS NULL OR s.end_date >= m.month_start)
),
churned_companies AS (
    SELECT
        company_id,
        subscription_id,
        DATE_TRUNC('month', end_date)::date AS churn_month
    FROM latest_company_status
    WHERE status = 'churned'
      AND end_date IS NOT NULL
)
SELECT
    c.churn_month,
    COUNT(*) AS churned_companies,
    COUNT(o.company_id) AS present_in_opening_base,
    COUNT(*) - COUNT(o.company_id) AS not_in_opening_base,
    ARRAY_AGG(c.company_id ORDER BY c.company_id)
        FILTER (WHERE o.company_id IS NULL) AS companies_not_in_opening_base
FROM churned_companies c
LEFT JOIN opening_customers o
    ON o.month_start = c.churn_month
   AND o.company_id = c.company_id
GROUP BY c.churn_month
ORDER BY c.churn_month;


SELECT
    company_id,
    id AS subscription_id,
    plan,
    status,
    start_date,
    end_date,
    mrr
FROM saas.legacy_subscriptions
WHERE company_id IN (103, 113)
ORDER BY company_id, start_date, id;

-- =====================================================
-- SAAS CUSTOMER RETENTION ANALYSIS
-- Step 1: Inspect available event types
-- =====================================================

SELECT
    event_type,
    COUNT(*) AS event_count,
    COUNT(DISTINCT company_id) AS unique_companies,
    MIN(event_date) AS first_event,
    MAX(event_date) AS last_event
FROM saas.legacy_events
GROUP BY event_type
ORDER BY event_count DESC;

-- =====================================================
-- Step 2: Inspect sample event properties
-- =====================================================

SELECT
    event_type,
    event_date,
    company_id,
    properties
FROM saas.legacy_events
WHERE event_type IN (
    'login',
    'feature_use',
    'report_view',
    'dashboard_view',
    'export',
    'api_call',
    'data_sync',
    'integration_setup',
    'invite_user',
    'billing_view'
)
ORDER BY event_date DESC
LIMIT 30;


-- =====================================================
-- Step 3: Event property completeness and API outcomes
-- =====================================================

SELECT
    event_type,
    COUNT(*) AS total_events,
    COUNT(*) FILTER (
        WHERE properties IS NULL
           OR properties::text IN ('', 'null', '{}')
    ) AS missing_or_empty_properties,
    COUNT(*) FILTER (
        WHERE event_type = 'api_call'
          AND properties ->> 'status_code' ~ '^[0-9]+$'
          AND (properties ->> 'status_code')::int BETWEEN 200 AND 299
    ) AS successful_api_calls,
    COUNT(*) FILTER (
        WHERE event_type = 'api_call'
          AND properties ->> 'status_code' ~ '^[0-9]+$'
          AND (properties ->> 'status_code')::int >= 400
    ) AS failed_api_calls
FROM saas.legacy_events
GROUP BY event_type
ORDER BY total_events DESC;


-- =====================================================
-- Step 4: Monthly product activity coverage
-- =====================================================

WITH qualifying_events AS (
    SELECT
        company_id,
        DATE_TRUNC('month', event_date)::date AS activity_month,
        event_type
    FROM saas.legacy_events
    WHERE event_type IN (
        'login',
        'feature_use',
        'report_view',
        'dashboard_view',
        'export',
        'import',
        'api_call',
        'file_upload',
        'data_sync',
        'search_performed',
        'alert_triggered',
        'comment_created',
        'webhook_received'
    )
)
SELECT
    activity_month,
    COUNT(*) AS total_events,
    COUNT(DISTINCT company_id) AS active_companies,
    COUNT(DISTINCT event_type) AS event_types_used
FROM qualifying_events
GROUP BY activity_month
ORDER BY activity_month;


-- =====================================================
-- Step 5: First product activity month per company
-- =====================================================

WITH qualifying_events AS (
    SELECT
        company_id,
        event_date,
        DATE_TRUNC('month', event_date)::date AS activity_month
    FROM saas.legacy_events
    WHERE event_type IN (
        'login',
        'feature_use',
        'report_view',
        'dashboard_view',
        'export',
        'import',
        'api_call',
        'file_upload',
        'data_sync',
        'search_performed',
        'alert_triggered',
        'comment_created',
        'webhook_received'
    )
)
SELECT
    company_id,
    MIN(activity_month) AS cohort_month,
    MIN(event_date) AS first_activity_date
FROM qualifying_events
GROUP BY company_id
ORDER BY cohort_month, company_id;


-- =====================================================
-- Step 6: Validate monthly cohort sizes
-- =====================================================

WITH qualifying_events AS (
    SELECT
        company_id,
        DATE_TRUNC('month', event_date)::date AS activity_month
    FROM saas.legacy_events
    WHERE event_type IN (
        'login',
        'feature_use',
        'report_view',
        'dashboard_view',
        'export',
        'import',
        'api_call',
        'file_upload',
        'data_sync',
        'search_performed',
        'alert_triggered',
        'comment_created',
        'webhook_received'
    )
),
company_cohorts AS (
    SELECT
        company_id,
        MIN(activity_month) AS cohort_month
    FROM qualifying_events
    GROUP BY company_id
)
SELECT
    cohort_month,
    COUNT(*) AS cohort_size,
    SUM(COUNT(*)) OVER () AS total_companies_with_activity
FROM company_cohorts
GROUP BY cohort_month
ORDER BY cohort_month;


-- =====================================================
-- Step 7: Monthly product activity retention
-- =====================================================

WITH qualifying_events AS (
    SELECT
        company_id,
        DATE_TRUNC('month', event_date)::date AS activity_month
    FROM saas.legacy_events
    WHERE event_type IN (
        'login',
        'feature_use',
        'report_view',
        'dashboard_view',
        'export',
        'import',
        'api_call',
        'file_upload',
        'data_sync',
        'search_performed',
        'alert_triggered',
        'comment_created',
        'webhook_received'
    )
),
company_cohorts AS (
    SELECT
        company_id,
        MIN(activity_month) AS cohort_month
    FROM qualifying_events
    GROUP BY company_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM company_cohorts
    GROUP BY cohort_month
),
monthly_activity AS (
    SELECT DISTINCT
        company_id,
        activity_month
    FROM qualifying_events
),
cohort_activity AS (
    SELECT
        c.cohort_month,
        (
            EXTRACT(YEAR FROM AGE(a.activity_month, c.cohort_month)) * 12
            + EXTRACT(MONTH FROM AGE(a.activity_month, c.cohort_month))
        )::int AS month_number,
        COUNT(DISTINCT a.company_id) AS active_companies
    FROM company_cohorts c
    JOIN monthly_activity a
        ON c.company_id = a.company_id
       AND a.activity_month >= c.cohort_month
    GROUP BY
        c.cohort_month,
        month_number
)
SELECT
    ca.cohort_month,
    ca.month_number,
    cs.cohort_size,
    ca.active_companies,
    ROUND(
        100.0 * ca.active_companies / cs.cohort_size,
        2
    ) AS retention_rate_pct,
    CASE
        WHEN ca.cohort_month = DATE '2024-10-01'
          OR ca.cohort_month = DATE '2025-01-01'
            THEN 'Very small cohort'
        WHEN ca.cohort_month = DATE '2024-12-01'
            THEN 'Small cohort'
        ELSE 'Main cohort'
    END AS cohort_note,
    CASE
        WHEN ca.cohort_month + (ca.month_number || ' months')::interval
             = DATE '2026-04-01'
            THEN 'Partial month'
        ELSE 'Full or historical month'
    END AS observation_note
FROM cohort_activity ca
JOIN cohort_sizes cs
    ON ca.cohort_month = cs.cohort_month
ORDER BY
    ca.cohort_month,
    ca.month_number;



-- =====================================================
-- Step 8: Complete monthly retention table (including zero-activity months)
-- =====================================================

WITH qualifying_events AS (
    SELECT
        company_id,
        DATE_TRUNC('month', event_date)::date AS activity_month
    FROM saas.legacy_events
    WHERE event_type IN (
        'login',
        'feature_use',
        'report_view',
        'dashboard_view',
        'export',
        'import',
        'api_call',
        'file_upload',
        'data_sync',
        'search_performed',
        'alert_triggered',
        'comment_created',
        'webhook_received'
    )
),
company_cohorts AS (
    SELECT
        company_id,
        MIN(activity_month) AS cohort_month
    FROM qualifying_events
    GROUP BY company_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM company_cohorts
    GROUP BY cohort_month
),
monthly_activity AS (
    SELECT DISTINCT
        company_id,
        activity_month
    FROM qualifying_events
),
cohort_monthly_activity AS (
    SELECT
        c.cohort_month,
        a.activity_month,
        COUNT(DISTINCT a.company_id) AS active_companies
    FROM company_cohorts c
    JOIN monthly_activity a
        ON c.company_id = a.company_id
       AND a.activity_month >= c.cohort_month
    GROUP BY
        c.cohort_month,
        a.activity_month
),
cohort_month_grid AS (
    SELECT
        cs.cohort_month,
        cs.cohort_size,
        gs.month_number,
        (
            cs.cohort_month
            + (gs.month_number || ' months')::interval
        )::date AS activity_month
    FROM cohort_sizes cs
    CROSS JOIN LATERAL GENERATE_SERIES(
        0,
        (
            (EXTRACT(YEAR FROM DATE '2026-04-01')
             - EXTRACT(YEAR FROM cs.cohort_month)) * 12
            + EXTRACT(MONTH FROM DATE '2026-04-01')
            - EXTRACT(MONTH FROM cs.cohort_month)
        )::int
    ) AS gs(month_number)
)
SELECT
    g.cohort_month,
    g.month_number,
    g.activity_month,
    g.cohort_size,
    COALESCE(a.active_companies, 0) AS active_companies,
    ROUND(
        100.0 * COALESCE(a.active_companies, 0) / g.cohort_size,
        2
    ) AS retention_rate_pct,
    CASE
        WHEN g.activity_month = DATE '2026-04-01'
            THEN 'Partial month'
        ELSE 'Full or historical month'
    END AS observation_note
FROM cohort_month_grid g
LEFT JOIN cohort_monthly_activity a
    ON g.cohort_month = a.cohort_month
   AND g.activity_month = a.activity_month
ORDER BY
    g.cohort_month,
    g.month_number;


-- =====================================================
-- Step 9: Validate product activity observation window
-- =====================================================

SELECT
    MIN(event_date) AS first_event_date,
    MAX(event_date) AS latest_event_date,
    COUNT(*) AS total_events,
    COUNT(DISTINCT company_id) AS companies_with_events
FROM saas.legacy_events
WHERE event_type IN (
    'login',
    'feature_use',
    'report_view',
    'dashboard_view',
    'export',
    'import',
    'api_call',
    'file_upload',
    'data_sync',
    'search_performed',
    'alert_triggered',
    'comment_created',
    'webhook_received'
);


-- =====================================================
-- Step 10: Cohort retention heatmap data
-- =====================================================

WITH qualifying_events AS (
    SELECT
        company_id,
        DATE_TRUNC('month', event_date)::date AS activity_month
    FROM saas.legacy_events
    WHERE event_type IN (
        'login',
        'feature_use',
        'report_view',
        'dashboard_view',
        'export',
        'import',
        'api_call',
        'file_upload',
        'data_sync',
        'search_performed',
        'alert_triggered',
        'comment_created',
        'webhook_received'
    )
),
company_cohorts AS (
    SELECT
        company_id,
        MIN(activity_month) AS cohort_month
    FROM qualifying_events
    GROUP BY company_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM company_cohorts
    GROUP BY cohort_month
),
monthly_activity AS (
    SELECT DISTINCT
        company_id,
        activity_month
    FROM qualifying_events
),
cohort_activity AS (
    SELECT
        c.cohort_month,
        (
            EXTRACT(YEAR FROM AGE(a.activity_month, c.cohort_month)) * 12
            + EXTRACT(MONTH FROM AGE(a.activity_month, c.cohort_month))
        )::int AS month_number,
        COUNT(DISTINCT a.company_id) AS active_companies
    FROM company_cohorts c
    JOIN monthly_activity a
        ON c.company_id = a.company_id
       AND a.activity_month >= c.cohort_month
    GROUP BY
        c.cohort_month,
        month_number
)
SELECT
    cs.cohort_month,
    cs.cohort_size,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 0) AS month_0,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 1) AS month_1,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 2) AS month_2,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 3) AS month_3,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 4) AS month_4,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 5) AS month_5,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 6) AS month_6,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 7) AS month_7,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 8) AS month_8,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 9) AS month_9,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 10) AS month_10,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 11) AS month_11,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 12) AS month_12,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 13) AS month_13,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 14) AS month_14,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 15) AS month_15,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 16) AS month_16,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 17) AS month_17,
    MAX(ca.active_companies) FILTER (WHERE ca.month_number = 18) AS month_18
FROM cohort_sizes cs
JOIN cohort_activity ca
    ON cs.cohort_month = ca.cohort_month
GROUP BY
    cs.cohort_month,
    cs.cohort_size
ORDER BY cs.cohort_month;



-- =====================================================
-- Step 11: Final heatmap-ready cohort retention matrix
-- =====================================================

WITH qualifying_events AS (
    SELECT
        company_id,
        DATE_TRUNC('month', event_date)::date AS activity_month
    FROM saas.legacy_events
    WHERE event_type IN (
        'login',
        'feature_use',
        'report_view',
        'dashboard_view',
        'export',
        'import',
        'api_call',
        'file_upload',
        'data_sync',
        'search_performed',
        'alert_triggered',
        'comment_created',
        'webhook_received'
    )
),
company_cohorts AS (
    SELECT
        company_id,
        MIN(activity_month) AS cohort_month
    FROM qualifying_events
    GROUP BY company_id
),
cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM company_cohorts
    GROUP BY cohort_month
),
monthly_activity AS (
    SELECT DISTINCT
        company_id,
        activity_month
    FROM qualifying_events
),
cohort_activity AS (
    SELECT
        c.cohort_month,
        a.activity_month,
        COUNT(DISTINCT a.company_id) AS active_companies
    FROM company_cohorts c
    JOIN monthly_activity a
        ON c.company_id = a.company_id
       AND a.activity_month >= c.cohort_month
    GROUP BY
        c.cohort_month,
        a.activity_month
),
cohort_month_grid AS (
    SELECT
        cs.cohort_month,
        cs.cohort_size,
        gs.month_number,
        (
            cs.cohort_month
            + (gs.month_number || ' months')::interval
        )::date AS activity_month
    FROM cohort_sizes cs
    CROSS JOIN LATERAL GENERATE_SERIES(
        0,
        (
            (EXTRACT(YEAR FROM DATE '2026-04-01')
             - EXTRACT(YEAR FROM cs.cohort_month)) * 12
            + EXTRACT(MONTH FROM DATE '2026-04-01')
            - EXTRACT(MONTH FROM cs.cohort_month)
        )::int
    ) AS gs(month_number)
),
complete_retention AS (
    SELECT
        g.cohort_month,
        g.cohort_size,
        g.month_number,
        COALESCE(a.active_companies, 0) AS active_companies
    FROM cohort_month_grid g
    LEFT JOIN cohort_activity a
        ON g.cohort_month = a.cohort_month
       AND g.activity_month = a.activity_month
)
SELECT
    cohort_month,
    cohort_size,
    MAX(active_companies) FILTER (WHERE month_number = 0) AS month_0,
    MAX(active_companies) FILTER (WHERE month_number = 1) AS month_1,
    MAX(active_companies) FILTER (WHERE month_number = 2) AS month_2,
    MAX(active_companies) FILTER (WHERE month_number = 3) AS month_3,
    MAX(active_companies) FILTER (WHERE month_number = 4) AS month_4,
    MAX(active_companies) FILTER (WHERE month_number = 5) AS month_5,
    MAX(active_companies) FILTER (WHERE month_number = 6) AS month_6,
    MAX(active_companies) FILTER (WHERE month_number = 7) AS month_7,
    MAX(active_companies) FILTER (WHERE month_number = 8) AS month_8,
    MAX(active_companies) FILTER (WHERE month_number = 9) AS month_9,
    MAX(active_companies) FILTER (WHERE month_number = 10) AS month_10,
    MAX(active_companies) FILTER (WHERE month_number = 11) AS month_11,
    MAX(active_companies) FILTER (WHERE month_number = 12) AS month_12,
    MAX(active_companies) FILTER (WHERE month_number = 13) AS month_13,
    MAX(active_companies) FILTER (WHERE month_number = 14) AS month_14,
    MAX(active_companies) FILTER (WHERE month_number = 15) AS month_15,
    MAX(active_companies) FILTER (WHERE month_number = 16) AS month_16,
    MAX(active_companies) FILTER (WHERE month_number = 17) AS month_17,
    MAX(active_companies) FILTER (WHERE month_number = 18) AS month_18
FROM complete_retention
GROUP BY cohort_month, cohort_size
ORDER BY cohort_month;
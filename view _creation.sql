---Aalytical sql view
--vw_invoice_summary
CREATE OR REPLACE VIEW vw_invoice_summary AS

WITH payment_totals AS (
    SELECT
        invoice_id,
        SUM(allocated_amount_inr) AS total_paid
    FROM payment_allocations
    GROUP BY invoice_id
)

SELECT
    i.invoice_id,
    i.customer_id,
    i.invoice_date,
    i.due_date,
    i.invoice_total_inr,

    COALESCE(p.total_paid, 0) AS total_paid,

    GREATEST(
        i.invoice_total_inr - COALESCE(p.total_paid, 0),
        0
    ) AS outstanding_amount,

    CASE
        WHEN i.invoice_total_inr - COALESCE(p.total_paid, 0) <= 0
            THEN 'Paid'

        WHEN COALESCE(p.total_paid, 0) > 0
            THEN 'Partially Paid'

        ELSE 'Unpaid'
    END AS payment_status,

    CASE
        WHEN i.invoice_total_inr - COALESCE(p.total_paid, 0) > 0
             AND CURRENT_DATE > i.due_date
        THEN CURRENT_DATE - i.due_date

        ELSE 0
    END AS days_overdue

FROM invoices i

LEFT JOIN payment_totals p
    ON i.invoice_id = p.invoice_id;

--To display result
SELECT *
FROM vw_invoice_summary
ORDER BY invoice_date DESC;	

-- total invoices
SELECT COUNT(*) AS total_invoices
FROM vw_invoice_summary;

--payment status 
SELECT
    payment_status,
    COUNT(*) AS invoice_count
FROM vw_invoice_summary
GROUP BY payment_status;

--financial summary
SELECT
    SUM(invoice_total_inr) AS total_invoiced,
    SUM(total_paid) AS total_paid,
    SUM(outstanding_amount) AS total_outstanding
FROM vw_invoice_summary;


---vw_customer_summary

CREATE OR REPLACE VIEW vw_customer_summary AS

SELECT
    c.customer_id,

    COUNT(v.invoice_id) AS total_invoices,

    COALESCE(SUM(v.invoice_total_inr), 0) AS total_invoiced,

    COALESCE(SUM(v.total_paid), 0) AS total_paid,

    COALESCE(SUM(v.outstanding_amount), 0) AS total_outstanding,

    COUNT(*) FILTER (
        WHERE v.payment_status = 'Paid'
    ) AS paid_invoices,

    COUNT(*) FILTER (
        WHERE v.payment_status = 'Partially Paid'
    ) AS partially_paid_invoices,

    COUNT(*) FILTER (
        WHERE v.payment_status = 'Unpaid'
    ) AS unpaid_invoices,

    COUNT(*) FILTER (
        WHERE v.days_overdue > 0
    ) AS overdue_invoices

FROM customers c

LEFT JOIN vw_invoice_summary v
    ON c.customer_id = v.customer_id

GROUP BY c.customer_id;

--To display result
SELECT * FROM vw_customer_summary
ORDER BY total_outstanding DESC;

--financial total
SELECT
    SUM(total_invoiced) AS total_invoiced,
    SUM(total_paid) AS total_paid,
    SUM(total_outstanding) AS total_outstanding
FROM vw_customer_summary;

--invoice count
SELECT
    SUM(total_invoices) AS total_invoices,
    SUM(paid_invoices) AS paid_invoices,
    SUM(partially_paid_invoices) AS partially_paid_invoices,
    SUM(unpaid_invoices) AS unpaid_invoices,
    SUM(overdue_invoices) AS overdue_invoices
FROM vw_customer_summary;

---vw_payment_summary

CREATE OR REPLACE VIEW vw_payment_summary AS

SELECT
    p.payment_id,
    p.customer_id,
    p.payment_date,
    p.payment_method,
	p.payment_amount_inr AS payment_amount,

    COALESCE(
        SUM(pa.allocated_amount_inr), 0
    ) AS allocated_amount,

    p.payment_amount_inr - COALESCE(
        SUM(pa.allocated_amount_inr), 0
    ) AS unallocated_amount,

    COUNT(pa.invoice_id) AS invoices_paid,

    CASE
        WHEN COALESCE(SUM(pa.allocated_amount_inr), 0) = 0
            THEN 'Unallocated'

        WHEN SUM(pa.allocated_amount_inr) < p.payment_amount_inr
            THEN 'Partially Allocated'

        ELSE 'Fully Allocated'
    END AS allocation_status

FROM payments p

LEFT JOIN payment_allocations pa
    ON p.payment_id = pa.payment_id

GROUP BY
    p.payment_id,
    p.customer_id,
    p.payment_date,
    p.payment_method,
    p.payment_amount_inr;

--payment_record
SELECT *
FROM vw_payment_summary
ORDER BY payment_date DESC;

--payment total
SELECT
    SUM(payment_amount) AS total_payments,
    SUM(allocated_amount) AS total_allocated,
    SUM(unallocated_amount) AS total_unallocated
FROM vw_payment_summary;

--allocation status
SELECT
    allocation_status,
    COUNT(*) AS payment_count
FROM vw_payment_summary
GROUP BY allocation_status;

---vw_account_recivable_aging
-- VIEW 5: ACCOUNTS RECEIVABLE AGING

CREATE OR REPLACE VIEW vw_ar_aging AS

SELECT
    invoice_id,
    customer_id,
    invoice_date,
    due_date,
    invoice_total_inr,
    total_paid,
    outstanding_amount,
    days_overdue,

    CASE
        WHEN days_overdue = 0
            THEN 'Not Due'

        WHEN days_overdue BETWEEN 1 AND 30
            THEN '0-30 Days'

        WHEN days_overdue BETWEEN 31 AND 60
            THEN '31-60 Days'

        WHEN days_overdue BETWEEN 61 AND 90
            THEN '61-90 Days'

        ELSE '90+ Days'
    END AS aging_bucket

FROM vw_invoice_summary

WHERE outstanding_amount > 0;

--result
SELECT *
FROM vw_ar_aging
ORDER BY days_overdue DESC;

--aging analysis
SELECT
    aging_bucket,
    COUNT(*) AS invoice_count,
    SUM(outstanding_amount) AS total_outstanding
FROM vw_ar_aging
GROUP BY aging_bucket
ORDER BY
    CASE aging_bucket
        WHEN 'Not Due' THEN 1
        WHEN '0-30 Days' THEN 2
        WHEN '31-60 Days' THEN 3
        WHEN '61-90 Days' THEN 4
        WHEN '90+ Days' THEN 5
    END;

---vw_monthly_collection

CREATE OR REPLACE VIEW vw_monthly_collection AS

SELECT
    DATE_TRUNC('month', p.payment_date)::DATE
        AS collection_month,

    COUNT(DISTINCT p.payment_id)
        AS total_transactions,

    COUNT(DISTINCT p.customer_id)
        AS total_customers,

    SUM(p.payment_amount_inr)
        AS total_payment_received,

    SUM(COALESCE(pa.allocated_amount_inr, 0))
        AS total_allocated,

    SUM(p.payment_amount_inr)
      - SUM(COALESCE(pa.allocated_amount_inr, 0))
        AS total_unallocated

FROM payments p

LEFT JOIN payment_allocations pa
    ON p.payment_id = pa.payment_id

GROUP BY
    DATE_TRUNC('month', p.payment_date)

ORDER BY collection_month;

--monthly collection
SELECT *
FROM vw_monthly_collection
ORDER BY collection_month;

--total collection
SELECT
    SUM(total_payment_received) AS total_received,
    SUM(total_allocated) AS total_allocated,
    SUM(total_unallocated) AS total_unallocated
FROM vw_monthly_collection;

---vw_dispute_summary

CREATE OR REPLACE VIEW vw_dispute_summary AS

SELECT
    d.dispute_id,
    d.invoice_id,
    i.customer_id,

    d.dispute_date,
    d.dispute_category,
    d.dispute_amount_inr,
    d.dispute_status,
    d.resolution_date,
    d.dispute_owner,

    DATE_TRUNC(
        'month',
        d.dispute_date
    )::DATE AS dispute_month,

    CASE
        WHEN d.resolution_date IS NOT NULL
        THEN d.resolution_date - d.dispute_date
        ELSE CURRENT_DATE - d.dispute_date
    END AS resolution_days,

    CASE
        WHEN d.resolution_date IS NOT NULL
            THEN 'Resolved'
        ELSE 'Pending'
    END AS resolution_status

FROM disputes d

LEFT JOIN invoices i
    ON d.invoice_id = i.invoice_id;

--result
SELECT *
FROM vw_dispute_summary
ORDER BY dispute_date DESC;

--dispute category
SELECT
    dispute_category,
    COUNT(*) AS total_disputes,
    SUM(dispute_amount_inr) AS total_disputed_amount
FROM vw_dispute_summary
GROUP BY dispute_category
ORDER BY total_disputed_amount DESC;

--dispute status
SELECT
    dispute_status,
    COUNT(*) AS total_disputes,
    SUM(dispute_amount_inr) AS disputed_amount
FROM vw_dispute_summary
GROUP BY dispute_status;

--customerwise dispute
SELECT
    customer_id,
    COUNT(*) AS total_disputes,
    SUM(dispute_amount_inr) AS total_disputed_amount
FROM vw_dispute_summary
GROUP BY customer_id
ORDER BY total_disputed_amount DESC;

---vw_avg_payment_days

SELECT
    i.customer_id,
    ROUND(
        AVG(p.payment_date - i.invoice_date),
        2
    ) AS avg_payment_days
FROM invoices i
JOIN payment_allocations pa
    ON i.invoice_id = pa.invoice_id
JOIN payments p
    ON pa.payment_id = p.payment_id
GROUP BY i.customer_id;


SELECT table_schema, table_name
FROM information_schema.views
WHERE table_name = 'vw_avg_payment_days';

--Basic sql
--Calculate total invoice value
SELECT 
 SUM(invoice_total_inr) AS Total_revenue
FROM invoices;

--Calculate total number of invoices
SELECT 
   COUNT(invoice_id) AS Total_invoices
From Invoices;

--Calculate total unique customers
SELECT
 COUNT(DISTINCT(customer_id)) AS unique_customer
FROM customers;

--Calculate invoice value by state
SELECT 
c.state, SUM(i.invoice_total_inr) AS invoice_value
FROM customers c
JOIN invoices i
ON c.customer_id = i.customer_id
GROUP BY c.state
ORDER BY invoice_value DESC;

--Top 10 customers by invoice value
SELECT 
c.customer_name, SUM(i.invoice_total_inr) AS invoice_value
FROM customers c
JOIN invoices i
ON i.customer_id = c.customer_id
GROUP BY c.customer_name
ORDER BY invoice_value DESC
LIMIT 10;

--Intermediate sql
--Total payments received by month
SELECT 
SUM(payment_amount_inr) AS total_payment,
DATE_TRUNC('month',payment_date) AS month
from payments
GROUP BY month
ORDER BY total_payment ASC;

--Total allocated payments
SELECT
payment_id,SUM(allocated_amount_inr) AS Total_payment 
FROM payment_allocations
GROUP BY payment_id
ORDER BY Total_payment DESC;

--Outstanding balance by invoice
select i.invoice_id,
i.invoice_total_inr AS invoice_amount,
COALESCE(SUM(p.allocated_amount_inr),0) AS allocated_amount,
i.invoice_total_inr - COALESCE(SUM(p.allocated_amount_inr),0) AS outstanding_balance
from invoices i
LEFT JOIN payment_allocations p
ON i.invoice_id = p.invoice_id
GROUP BY i.invoice_id,i.invoice_total_inr
ORDER BY outstanding_balance DESC;

--Overdue invoice identification
select i.invoice_id,
i.invoice_total_inr - COALESCE(SUM(p.allocated_amount_inr),0) AS outstanding_balance,
CASE
    WHEN i.due_date < CURRENT_DATE
	AND i.invoice_total_inr - COALESCE(SUM(p.allocated_amount_inr),0) > 0
	THEN 'overdue'
	ELSE 'Not overdue'
END AS invoice_status 
From invoices i
LEFT JOIN payment_allocations p
ON i.invoice_id = p.invoice_id 
GROUP BY i.invoice_id,i.invoice_total_inr,i.due_date
ORDER BY outstanding_balance DESC;

--Partial Payment Identification
SELECT 
i.invoice_id,
i.invoice_total_inr AS invoice_amount,
COALESCE(SUM(p.allocated_amount_inr),0) AS allocated_amount,
 CASE 
      WHEN COALESCE(SUM(p.allocated_amount_inr),0) = i.invoice_total_inr
	  THEN 'Fully Paid'
	  WHEN  COALESCE(SUM(p.allocated_amount_inr),0) > 0
	  AND COALESCE(SUM(p.allocated_amount_inr),0) < i.invoice_total_inr
	  THEN 'Partially Paid'
	  ELSE 'Unpaid'
       
END AS Payment_status
FROM invoices i
LEFT JOIN payment_allocations p
ON i.invoice_id = p.invoice_id
GROUP BY i.invoice_id,i.invoice_total_inr
ORDER BY payment_status ASC;

--Calculate the total disputed invoice amount for each dispute reason
SELECT dispute_category,
   SUM(dispute_amount_inr) AS dispute_amount
FROM disputes
GROUP BY dispute_category
ORDER BY SUM(dispute_amount_inr) DESC;

--Identify how much money remains unallocated for each payment
SELECT  
p.payment_id, 
p.payment_amount_inr AS payment_amount,
COALESCE(SUM(pa.allocated_amount_inr),0) AS allocated_amount,
p.payment_amount_inr - COALESCE(SUM(pa.allocated_amount_inr),0)  AS unallocated_amount
FROM payments p
LEFT JOIN payment_allocations pa
ON p.payment_id = pa.payment_id
GROUP BY p.payment_id,p.payment_amount_inr
ORDER BY unallocated_amount DESC;

--Calculate the average number of days customers take to pay their invoices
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
GROUP BY i.customer_id
ORDER BY avg_payment_days DESC;
       
--Adavnced sql
--Rank customers by overdue amount
WITH overdue_invoices AS (
    SELECT
        i.invoice_id,
        i.customer_id,
        i.invoice_total_inr,
        i.due_date,
        i.invoice_total_inr -
        COALESCE(SUM(pa.allocated_amount_inr), 0)
            AS outstanding_balance
    FROM invoices i
    LEFT JOIN payment_allocations pa
        ON i.invoice_id = pa.invoice_id
    WHERE i.due_date < CURRENT_DATE
    GROUP BY
        i.invoice_id,
        i.customer_id,
        i.invoice_total_inr,
        i.due_date
),

customer_overdue AS (
    SELECT
        customer_id,
        SUM(outstanding_balance) AS total_overdue_amount
    FROM overdue_invoices
    WHERE outstanding_balance > 0
    GROUP BY customer_id
)

SELECT
    customer_id,
    total_overdue_amount,
    RANK() OVER (
        ORDER BY total_overdue_amount DESC
    ) AS customer_rank
FROM customer_overdue
ORDER BY customer_rank;

--Find customers with repeated disputes

 WITH repeat_customers AS(
SELECT i.customer_id,
COUNT(DISTINCT(d.dispute_id)) AS total_disputes
FROM disputes d
JOIN invoices i
ON d.invoice_id = i.invoice_id
GROUP BY i.customer_id
 )
 
SELECT customer_id,
       total_disputes
FROM repeat_customers
WHERE total_disputes > 2
ORDER BY total_disputes DESC;

--Find customers paying slower than average
WITH avg_payment_day AS(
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
GROUP BY i.customer_id
ORDER BY avg_payment_days DESC
)
  
  SELECT customer_id,
  ROUND(avg_payment_days) AS avg_payment_days
  FROM avg_payment_day
  WHERE avg_payment_days > (
SELECT AVG(avg_payment_days)
FROM avg_payment_day)
ORDER BY avg_payment_days DESC;

--Month-over-month invoice growth
WITH monthly_invoices AS (
    SELECT
        DATE_TRUNC('month', invoice_date)::date AS invoice_month,
        SUM(invoice_total_inr) AS invoice_value
    FROM invoices
    GROUP BY DATE_TRUNC('month', invoice_date)
),

monthly_comparison AS (
    SELECT
        invoice_month,
        invoice_value,
        LAG(invoice_value) OVER (
            ORDER BY invoice_month
        ) AS previous_month_value
    FROM monthly_invoices
)

SELECT
    invoice_month,
    invoice_value,
    previous_month_value,
    ROUND(
        (invoice_value - previous_month_value) * 100.0
        / NULLIF(previous_month_value, 0),
        2
    ) AS growth_percentage
FROM monthly_comparison
ORDER BY invoice_month;
  
--Find the top three customers in each industry based on their total invoice value
WITH customer_comparison AS (
    SELECT
        c.industry,
        c.customer_id,
        c.customer_name,
        SUM(i.invoice_total_inr) AS total_value
    FROM customers c
    JOIN invoices i
        ON c.customer_id = i.customer_id
    GROUP BY
        c.industry,
        c.customer_id,
        c.customer_name
),

customer_ranking AS (
    SELECT
        industry,
        customer_name,
        total_value,
        ROW_NUMBER() OVER (
            PARTITION BY industry
            ORDER BY total_value DESC, customer_id
        ) AS customer_rank
    FROM customer_comparison
)

SELECT
    industry,
    customer_name,
    total_value,
    customer_rank
FROM customer_ranking
WHERE customer_rank <= 3
ORDER BY industry, customer_rank;

--Find customers who have had overdue invoices more than once.
WITH customer_due AS (
SELECT
        i.invoice_id,
        i.customer_id,
        i.invoice_total_inr,
        i.due_date,
        i.invoice_total_inr -
        COALESCE(SUM(pa.allocated_amount_inr), 0)
            AS outstanding_balance
    FROM invoices i
    LEFT JOIN payment_allocations pa
        ON i.invoice_id = pa.invoice_id
    WHERE i.due_date < CURRENT_DATE
    GROUP BY
        i.invoice_id,
        i.customer_id,
        i.invoice_total_inr,
        i.due_date
),
overdue_count AS (
SELECT customer_id,
COUNT(invoice_id) AS overdue_invoice_count
FROM customer_due
WHERE outstanding_balance >0
GROUP BY customer_id
HAVING COUNT(invoice_id) > 1 )

SELECT 
   oc.customer_id,
   c.customer_name,
   oc.overdue_invoice_count
FROM overdue_count oc
JOIN customers c
ON oc.customer_id = c.customer_id
ORDER BY oc.overdue_invoice_count DESC; 

--Calculate daily payment collections and their cumulative total over time
WITH total_collection AS(
SELECT payment_date,
       SUM(payment_amount_inr) AS total_collections
FROM payments
GROUP BY payment_date
ORDER BY SUM(payment_amount_inr) DESC
),
daily_collection AS (
SELECT payment_date,
       total_collections,
	   SUM(total_collections) OVER (
            ORDER BY payment_date
            ROWS BETWEEN UNBOUNDED PRECEDING
            AND CURRENT ROW
        ) AS running_collection
FROM total_collection
)
SELECT payment_date,
	  total_collections,
	  running_collection
FROM daily_collection
ORDER BY payment_daTE
;

--Identify invoices that received more than one payment allocation
select * from payment_allocations
SELECT 
     i.invoice_id,
      i.invoice_total_inr AS invoice_amount,
	  SUM(pa.allocated_amount_inr) AS allocated_amount,
	  COUNT(pa.payment_id) AS payment_count
FROM invoices i
JOIN payment_allocations pa
ON i.invoice_id = pa.invoice_id
GROUP BY i.invoice_id,
          i.invoice_total_inr
HAVING COUNT(pa.payment_id) > 1
ORDER BY payment_count DESC;
		  
--Identify payments where the total allocated amount is greater than the actual payment amount
WITH allocated_amount AS (
    SELECT
        p.payment_id,
        p.payment_amount_inr AS payment_amount,
        COALESCE(SUM(pa.allocated_amount_inr), 0)
            AS allocated_amount
    FROM payments p
    LEFT JOIN payment_allocations pa
        ON p.payment_id = pa.payment_id
    GROUP BY
        p.payment_id,
        p.payment_amount_inr
)

SELECT
    payment_id,
    payment_amount,
    allocated_amount,
    allocated_amount - payment_amount AS exception_amount
FROM allocated_amount
WHERE allocated_amount > payment_amount
ORDER BY exception_amount DESC;

--Customer collection performance
WITH invoice_totals AS (
    SELECT
        customer_id,
        SUM(invoice_total_inr) AS total_invoice
    FROM invoices
    GROUP BY customer_id
),

collection_totals AS (
    SELECT
        i.customer_id,
        SUM(pa.allocated_amount_inr) AS total_collected
    FROM invoices i
    JOIN payment_allocations pa
        ON i.invoice_id = pa.invoice_id
    GROUP BY i.customer_id
),

customer_performance AS (
    SELECT
        it.customer_id,
        it.total_invoice,
        COALESCE(ct.total_collected, 0) AS total_collected,
        it.total_invoice -
        COALESCE(ct.total_collected, 0) AS outstanding_amount
    FROM invoice_totals it
    LEFT JOIN collection_totals ct
        ON it.customer_id = ct.customer_id
)

SELECT
    customer_id,
    total_invoice,
    total_collected,
    outstanding_amount,
    ROUND(
        total_collected * 100.0 /
        NULLIF(total_invoice, 0),
        2
    ) AS collection_percentage
FROM customer_performance
ORDER BY collection_percentage DESC;



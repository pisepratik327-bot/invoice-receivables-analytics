-- check row count
SELECT 'customers' AS table_name, COUNT(*) AS total_records FROM customers
UNION ALL
SELECT 'disputes', COUNT(*) FROM disputes
UNION ALL
SELECT 'invoice_lines', COUNT(*) FROM invoice_lines
UNION ALL
SELECT 'invoices', COUNT(*) FROM invoices
UNION ALL
SELECT 'payment_allocations', COUNT(*) FROM payment_allocations
UNION ALL
SELECT 'payments', COUNT(*) FROM payments;

-- check primary key
SELECT
    tc.table_name,
    kcu.column_name AS primary_key_column
FROM information_schema.table_constraints tc
JOIN information_schema.key_column_usage kcu
    ON tc.constraint_name = kcu.constraint_name
    AND tc.table_schema = kcu.table_schema
WHERE tc.constraint_type = 'PRIMARY KEY'
AND tc.table_schema = 'public';

--check duplicates IDs
SELECT customer_id, COUNT(*)
FROM customers
GROUP BY customer_id
HAVING COUNT(*) > 1;

--check duplicate invoice IDs
SELECT invoice_id, COUNT(*)
FROM invoices
GROUP BY invoice_id
HAVING COUNT(*) > 1;

--check null values in IDs
SELECT *
FROM invoices
WHERE invoice_id IS NULL
   OR customer_id IS NULL;

--check invalid customer relations
SELECT i.*
FROM invoices i
LEFT JOIN customers c
    ON i.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- check negative financial amount
SELECT *
FROM invoices
WHERE invoice_total_inr < 0
   OR outstanding_amount < 0;

-- check invalid invoice date
SELECT *
FROM invoices
WHERE due_date < invoice_date;

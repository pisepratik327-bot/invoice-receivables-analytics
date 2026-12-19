--Customer table
CREATE TABLE customers (
    customer_id VARCHAR(20) PRIMARY KEY,
    customer_name VARCHAR(100),
    industry VARCHAR(50),
    city VARCHAR(50),
    state VARCHAR(50),
    credit_limit_inr NUMERIC(12,2),
    payment_terms_days INTEGER,
    customer_segment VARCHAR(30),
    is_active BOOLEAN
);

---invoices table

CREATE TABLE invoices (
    invoice_id VARCHAR(20) PRIMARY KEY,
    customer_id VARCHAR(20),
    invoice_date DATE,
    due_date DATE,
    invoice_status VARCHAR(30),
    currency VARCHAR(10),
    subtotal_inr NUMERIC(14,2),
    tax_rate NUMERIC(5,2),
    tax_amount_inr NUMERIC(14,2),
    invoice_total_inr NUMERIC(14,2),
    due_month VARCHAR(20),
    invoice_month VARCHAR(20),
    days_to_due INTEGER
);

--Disputes table

CREATE TABLE disputes (
    dispute_id VARCHAR(20) PRIMARY KEY,
    invoice_id VARCHAR(20),
    dispute_date DATE,
    dispute_category VARCHAR(100),
    dispute_amount_inr NUMERIC(14,2),
    dispute_status VARCHAR(30),
    resolution_date DATE,
    dispute_owner VARCHAR(100),
    resolution_date_status VARCHAR(20),
    dispute_month VARCHAR(20)
);

--invoice_lines

CREATE TABLE invoice_lines (
    invoice_id VARCHAR(20),
    line_number INTEGER,
    product_id VARCHAR(20),
    quantity INTEGER,
    unit_price_inr NUMERIC(14,2),
    discount_pct NUMERIC(5,2),
    line_total_inr NUMERIC(14,2),

    PRIMARY KEY (invoice_id, line_number),

    FOREIGN KEY (invoice_id)
    REFERENCES invoices(invoice_id)
);

--payment_allocations

CREATE TABLE payment_allocations (
    allocation_id VARCHAR(20) PRIMARY KEY,
    payment_id VARCHAR(20),
    invoice_id VARCHAR(20),
    allocation_date DATE,
    allocated_amount_inr NUMERIC(14,2),
    allocation_month VARCHAR(20),

    FOREIGN KEY (invoice_id)
    REFERENCES invoices(invoice_id)
);


--payments

CREATE TABLE payments (
    payment_id VARCHAR(20) PRIMARY KEY,
    customer_id VARCHAR(20),
    payment_date DATE,
    payment_method VARCHAR(30),
    payment_reference VARCHAR(50),
    payment_amount_inr NUMERIC(14,2),
    payment_status VARCHAR(30),

    FOREIGN KEY (customer_id)
    REFERENCES customers(customer_id)
);

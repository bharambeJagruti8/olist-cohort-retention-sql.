-- =====================================================
-- Olist E-commerce: Customer Cohort Retention Analysis
-- Database: PostgreSQL
-- =====================================================

-- -----------------------------------------------------
-- 1. SCHEMA
-- (Load CSVs in this order: customers, orders, order_items, order_payments)
-- -----------------------------------------------------
CREATE TABLE customers (
    customer_id              VARCHAR(50) PRIMARY KEY,
    customer_unique_id       VARCHAR(50) NOT NULL,
    customer_zip_code_prefix INT,
    customer_city            VARCHAR(100),
    customer_state           CHAR(2)
);

CREATE TABLE orders (
    order_id                       VARCHAR(50) PRIMARY KEY,
    customer_id                    VARCHAR(50) NOT NULL REFERENCES customers(customer_id),
    order_status                   VARCHAR(20),
    order_purchase_timestamp       TIMESTAMP,
    order_approved_at              TIMESTAMP,
    order_delivered_carrier_date   TIMESTAMP,
    order_delivered_customer_date  TIMESTAMP,
    order_estimated_delivery_date  TIMESTAMP
);

CREATE TABLE order_items (
    order_id            VARCHAR(50) REFERENCES orders(order_id),
    order_item_id       INT,
    product_id          VARCHAR(50),
    seller_id           VARCHAR(50),
    shipping_limit_date TIMESTAMP,
    price               NUMERIC(10,2),
    freight_value       NUMERIC(10,2),
    PRIMARY KEY (order_id, order_item_id)
);

CREATE TABLE order_payments (
    order_id             VARCHAR(50) REFERENCES orders(order_id),
    payment_sequential   INT,
    payment_type         VARCHAR(20),
    payment_installments INT,
    payment_value        NUMERIC(10,2),
    PRIMARY KEY (order_id, payment_sequential)
);

-- -----------------------------------------------------
-- 2. LOAD CHECK
-- -----------------------------------------------------
SELECT 'customers' AS tbl, COUNT(*) FROM customers
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'order_payments', COUNT(*) FROM order_payments;

-- -----------------------------------------------------
-- 3. DATA CLEANING / EXPLORATION
-- -----------------------------------------------------
-- customer_id is new for every order; customer_unique_id is the real person
SELECT
    COUNT(DISTINCT customer_id)        AS total_customer_ids,
    COUNT(DISTINCT customer_unique_id) AS real_unique_customers
FROM customers;

-- Order status distribution
SELECT order_status, COUNT(*) AS total_orders
FROM orders
GROUP BY order_status
ORDER BY total_orders DESC;

-- -----------------------------------------------------
-- 4. VIEWS
-- -----------------------------------------------------
-- Delivered orders only, tied to the real customer
CREATE VIEW clean_orders AS
SELECT
    o.order_id,
    c.customer_unique_id,
    c.customer_state,
    o.order_purchase_timestamp
FROM orders o
JOIN customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_purchase_timestamp IS NOT NULL;

-- Each customer's cohort = month of first purchase
CREATE VIEW customer_cohort AS
SELECT
    customer_unique_id,
    DATE_TRUNC('month', MIN(order_purchase_timestamp))::date AS cohort_month
FROM clean_orders
GROUP BY customer_unique_id;

-- Every order labelled with months since the customer's cohort month
CREATE VIEW cohort_activity AS
SELECT
    cc.customer_unique_id,
    cc.cohort_month,
    DATE_TRUNC('month', co.order_purchase_timestamp)::date AS order_month,
    (
        (EXTRACT(YEAR FROM co.order_purchase_timestamp) - EXTRACT(YEAR FROM cc.cohort_month)) * 12
        + (EXTRACT(MONTH FROM co.order_purchase_timestamp) - EXTRACT(MONTH FROM cc.cohort_month))
    )::int AS month_number
FROM clean_orders co
JOIN customer_cohort cc
  ON co.customer_unique_id = cc.customer_unique_id;

-- -----------------------------------------------------
-- 5. COHORT SIZES AND OVERALL RETENTION BY MONTH NUMBER
-- -----------------------------------------------------
SELECT cohort_month, COUNT(*) AS new_customers
FROM customer_cohort
GROUP BY cohort_month
ORDER BY cohort_month;

SELECT month_number, COUNT(DISTINCT customer_unique_id) AS active_customers
FROM cohort_activity
GROUP BY month_number
ORDER BY month_number;

-- -----------------------------------------------------
-- 6. RETENTION GRID (long format, used for the heatmap)
-- Cohorts before 2017 are excluded (tiny sample sizes)
-- -----------------------------------------------------
WITH cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT customer_unique_id) AS total_customers
    FROM cohort_activity
    WHERE month_number = 0
    GROUP BY cohort_month
),
retained AS (
    SELECT cohort_month, month_number, COUNT(DISTINCT customer_unique_id) AS active_customers
    FROM cohort_activity
    GROUP BY cohort_month, month_number
)
SELECT
    r.cohort_month,
    cs.total_customers,
    r.month_number,
    r.active_customers,
    ROUND(100.0 * r.active_customers / cs.total_customers, 2) AS retention_pct
FROM retained r
JOIN cohort_size cs ON r.cohort_month = cs.cohort_month
WHERE r.cohort_month >= '2017-01-01'
ORDER BY r.cohort_month, r.month_number;

-- -----------------------------------------------------
-- 7. RETENTION GRID (pivoted)
-- -----------------------------------------------------
WITH cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT customer_unique_id) AS total_customers
    FROM cohort_activity
    WHERE month_number = 0
    GROUP BY cohort_month
),
retained AS (
    SELECT cohort_month, month_number, COUNT(DISTINCT customer_unique_id) AS active_customers
    FROM cohort_activity
    GROUP BY cohort_month, month_number
)
SELECT
    r.cohort_month,
    cs.total_customers,
    ROUND(100.0 * MAX(r.active_customers) FILTER (WHERE r.month_number = 1)  / cs.total_customers, 2) AS month_1,
    ROUND(100.0 * MAX(r.active_customers) FILTER (WHERE r.month_number = 2)  / cs.total_customers, 2) AS month_2,
    ROUND(100.0 * MAX(r.active_customers) FILTER (WHERE r.month_number = 3)  / cs.total_customers, 2) AS month_3,
    ROUND(100.0 * MAX(r.active_customers) FILTER (WHERE r.month_number = 6)  / cs.total_customers, 2) AS month_6,
    ROUND(100.0 * MAX(r.active_customers) FILTER (WHERE r.month_number = 12) / cs.total_customers, 2) AS month_12
FROM retained r
JOIN cohort_size cs ON r.cohort_month = cs.cohort_month
WHERE r.cohort_month >= '2017-01-01'
GROUP BY r.cohort_month, cs.total_customers
ORDER BY r.cohort_month;

-- -----------------------------------------------------
-- 8. DEEP DIVE: REPEAT-PURCHASE RATE BY STATE
-- (states with at least 500 customers)
-- -----------------------------------------------------
SELECT
    customer_state,
    COUNT(DISTINCT customer_unique_id) AS total_customers,
    COUNT(DISTINCT customer_unique_id) FILTER (WHERE order_count > 1) AS repeat_customers,
    ROUND(100.0 * COUNT(DISTINCT customer_unique_id) FILTER (WHERE order_count > 1)
          / COUNT(DISTINCT customer_unique_id), 2) AS repeat_pct
FROM (
    SELECT customer_unique_id, customer_state,
           COUNT(*) OVER (PARTITION BY customer_unique_id) AS order_count
    FROM clean_orders
) t
GROUP BY customer_state
HAVING COUNT(DISTINCT customer_unique_id) >= 500
ORDER BY repeat_pct DESC;

-- -----------------------------------------------------
-- 9. DEEP DIVE: REPEAT-PURCHASE RATE BY FIRST-ORDER PAYMENT TYPE
-- -----------------------------------------------------
WITH first_orders AS (
    SELECT DISTINCT ON (customer_unique_id)
        customer_unique_id, order_id
    FROM clean_orders
    ORDER BY customer_unique_id, order_purchase_timestamp
),
first_payment AS (
    SELECT DISTINCT ON (order_id)
        order_id, payment_type
    FROM order_payments
    ORDER BY order_id, payment_value DESC
),
order_counts AS (
    SELECT customer_unique_id, COUNT(*) AS order_count
    FROM clean_orders
    GROUP BY customer_unique_id
)
SELECT
    fp.payment_type,
    COUNT(*) AS total_customers,
    COUNT(*) FILTER (WHERE oc.order_count > 1) AS repeat_customers,
    ROUND(100.0 * COUNT(*) FILTER (WHERE oc.order_count > 1) / COUNT(*), 2) AS repeat_pct
FROM first_orders fo
JOIN first_payment fp ON fo.order_id = fp.order_id
JOIN order_counts oc ON fo.customer_unique_id = oc.customer_unique_id
GROUP BY fp.payment_type
ORDER BY total_customers DESC;

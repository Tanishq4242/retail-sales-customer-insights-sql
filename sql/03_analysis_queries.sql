-- 03_analysis_queries.sql
-- Recognized revenue for this portfolio project means Delivered orders only.

-- Reusable order-level totals. Keep every order here so status analyses can use it.
CREATE VIEW IF NOT EXISTS vw_order_summary AS
SELECT
    o.order_id,
    o.customer_id,
    o.order_date,
    o.order_status,
    o.payment_method,
    SUM(oi.quantity * oi.unit_price) AS order_total,
    SUM(oi.quantity) AS units_in_order
FROM orders AS o
JOIN order_items AS oi ON oi.order_id = o.order_id
GROUP BY o.order_id, o.customer_id, o.order_date, o.order_status, o.payment_method;

-- Revenue view applies the project's delivered-only definition once.
CREATE VIEW IF NOT EXISTS vw_delivered_sales AS
SELECT *
FROM vw_order_summary
WHERE order_status = 'Delivered';

-- 1. Executive KPIs: recognized revenue, delivered orders, buyers, average order value.
SELECT
    ROUND(SUM(order_total), 2) AS recognized_revenue,
    COUNT(*) AS delivered_orders,
    COUNT(DISTINCT customer_id) AS unique_buyers,
    ROUND(AVG(order_total), 2) AS average_order_value
FROM vw_delivered_sales;

-- 2. Monthly revenue and month-over-month change (LAG window function).
WITH monthly_revenue AS (
    SELECT strftime('%Y-%m', order_date) AS sales_month,
           SUM(order_total) AS revenue
    FROM vw_delivered_sales
    GROUP BY strftime('%Y-%m', order_date)
),
revenue_with_previous_month AS (
    SELECT sales_month,
           revenue,
           LAG(revenue) OVER (ORDER BY sales_month) AS previous_month_revenue
    FROM monthly_revenue
)
SELECT sales_month,
       ROUND(revenue, 2) AS revenue,
       ROUND(previous_month_revenue, 2) AS previous_month_revenue,
       ROUND(100.0 * (revenue - previous_month_revenue) / NULLIF(previous_month_revenue, 0), 1) AS mom_change_pct
FROM revenue_with_previous_month
ORDER BY sales_month;

-- 3. Category revenue, units sold, and share of recognized revenue.
WITH category_sales AS (
    SELECT c.category_name,
           SUM(oi.quantity) AS units_sold,
           SUM(oi.quantity * oi.unit_price) AS revenue
    FROM categories AS c
    JOIN products AS p ON p.category_id = c.category_id
    JOIN order_items AS oi ON oi.product_id = p.product_id
    JOIN orders AS o ON o.order_id = oi.order_id
    WHERE o.order_status = 'Delivered'
    GROUP BY c.category_id, c.category_name
)
SELECT category_name,
       units_sold,
       ROUND(revenue, 2) AS revenue,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 1) AS revenue_share_pct
FROM category_sales
ORDER BY revenue DESC;

-- 4. Top five products by recognized revenue.
SELECT p.product_name,
       c.category_name,
       SUM(oi.quantity) AS units_sold,
       ROUND(SUM(oi.quantity * oi.unit_price), 2) AS revenue
FROM products AS p
JOIN categories AS c ON c.category_id = p.category_id
JOIN order_items AS oi ON oi.product_id = p.product_id
JOIN orders AS o ON o.order_id = oi.order_id
WHERE o.order_status = 'Delivered'
GROUP BY p.product_id, p.product_name, c.category_name
ORDER BY revenue DESC
LIMIT 5;

-- 5. Customers with no delivered orders (includes customers with no orders).
SELECT c.customer_id, c.customer_name, c.city, c.state
FROM customers AS c
LEFT JOIN (
    SELECT DISTINCT customer_id
    FROM orders
    WHERE order_status = 'Delivered'
) AS delivered_customers ON delivered_customers.customer_id = c.customer_id
WHERE delivered_customers.customer_id IS NULL
ORDER BY c.customer_id;

-- 6. Repeat buyers and their lifetime recognized value (HAVING filters aggregates).
SELECT c.customer_id,
       c.customer_name,
       COUNT(*) AS delivered_order_count,
       ROUND(SUM(ds.order_total), 2) AS lifetime_revenue
FROM customers AS c
JOIN vw_delivered_sales AS ds ON ds.customer_id = c.customer_id
GROUP BY c.customer_id, c.customer_name
HAVING COUNT(*) >= 2
ORDER BY lifetime_revenue DESC;

-- 7. Revenue by payment method and each method's share of recognized revenue.
WITH payment_sales AS (
    SELECT payment_method, COUNT(*) AS delivered_orders, SUM(order_total) AS revenue
    FROM vw_delivered_sales
    GROUP BY payment_method
)
SELECT payment_method,
       delivered_orders,
       ROUND(revenue, 2) AS revenue,
       ROUND(100.0 * revenue / SUM(revenue) OVER (), 1) AS revenue_share_pct
FROM payment_sales
ORDER BY revenue DESC;

-- 8. Order status mix; the percentage denominator is all orders.
SELECT order_status,
       COUNT(*) AS order_count,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM orders), 1) AS order_share_pct
FROM orders
GROUP BY order_status
ORDER BY order_count DESC, order_status;

-- 9. Product rank within each category (DENSE_RANK window function).
WITH product_sales AS (
    SELECT c.category_name,
           p.product_name,
           SUM(oi.quantity * oi.unit_price) AS revenue
    FROM categories AS c
    JOIN products AS p ON p.category_id = c.category_id
    JOIN order_items AS oi ON oi.product_id = p.product_id
    JOIN orders AS o ON o.order_id = oi.order_id
    WHERE o.order_status = 'Delivered'
    GROUP BY c.category_id, c.category_name, p.product_id, p.product_name
)
SELECT category_name,
       product_name,
       ROUND(revenue, 2) AS revenue,
       DENSE_RANK() OVER (PARTITION BY category_name ORDER BY revenue DESC) AS category_rank
FROM product_sales
ORDER BY category_name, category_rank, product_name;

-- 10. Customer value segments based on delivered lifetime revenue (CASE expression).
WITH customer_value AS (
    SELECT c.customer_id,
           c.customer_name,
           COALESCE(SUM(ds.order_total), 0) AS lifetime_revenue
    FROM customers AS c
    LEFT JOIN vw_delivered_sales AS ds ON ds.customer_id = c.customer_id
    GROUP BY c.customer_id, c.customer_name
)
SELECT customer_id,
       customer_name,
       ROUND(lifetime_revenue, 2) AS lifetime_revenue,
       CASE
           WHEN lifetime_revenue >= 10000 THEN 'High value'
           WHEN lifetime_revenue >= 5000 THEN 'Mid value'
           WHEN lifetime_revenue > 0 THEN 'Low value'
           ELSE 'No delivered purchase'
       END AS customer_segment
FROM customer_value
ORDER BY lifetime_revenue DESC, customer_id;

-- 11. Average units per delivered order (basket-size analysis).
SELECT ROUND(AVG(units_in_order), 2) AS avg_units_per_order,
       MIN(units_in_order) AS smallest_order_units,
       MAX(units_in_order) AS largest_order_units
FROM vw_delivered_sales;


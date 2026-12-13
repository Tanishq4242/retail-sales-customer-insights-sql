# Retail Sales & Customer Insights (SQL)

A compact portfolio project that analyzes a fictional online retailer's orders, products, and customers. The data is synthetic. The project is designed to be easy to run locally and easy to discuss in a SQL interview.

## Questions explored

- What are recognized revenue, delivered orders, unique buyers, and average order value?
- How does revenue change month over month?
- Which product categories and products generate the most sales?
- Who are the repeat and high-value customers?
- Which customers have never placed a delivered order?
- What is the order-status mix, and how large are typical baskets?
- Which products lead within each category?

## SQL skills demonstrated

`JOIN`, `LEFT JOIN`, `GROUP BY`, `HAVING`, `CASE`, correlated and derived subqueries, CTEs, views, aggregate functions, date grouping, and window functions (`LAG`, `DENSE_RANK`, `SUM OVER`). The schema also uses primary keys, foreign keys, `CHECK` constraints, and indexes.

## Project structure

- `sql/01_schema.sql` — creates the relational schema and indexes.
- `sql/02_seed_data.sql` — inserts fictional customers, products, and order line items.
- `sql/03_analysis_queries.sql` — creates analysis views and runs the business questions.

## Run it

Install the SQLite command-line tool, then run these commands from the project folder:

```powershell
sqlite3 retail_analytics.db ".read sql/01_schema.sql"
sqlite3 retail_analytics.db ".read sql/02_seed_data.sql"
sqlite3 retail_analytics.db ".read sql/03_analysis_queries.sql"
```

The scripts use SQLite SQL and the window functions require SQLite 3.25 or newer. The seed statements use `INSERT OR IGNORE`, so loading the seed more than once will not duplicate records.

## Data model

```mermaid
erDiagram
    CUSTOMERS ||--o{ ORDERS : places
    ORDERS ||--|{ ORDER_ITEMS : contains
    PRODUCTS ||--o{ ORDER_ITEMS : appears_in
    CATEGORIES ||--o{ PRODUCTS : groups
```

`order_items.unit_price` stores the price at the time of purchase, so historical order values remain stable if a product's current catalog price changes.

## Metric definition

For this project, **recognized revenue** includes orders with status `Delivered`. Cancelled, returned, and still-processing orders are excluded. Order value is calculated from the quantity and price snapshot on each line item. This is a simple portfolio definition, not an accounting policy.

## Interview walkthrough

1. Start with the schema: explain the one-to-many relationships and why order lines hold a purchase-time price.
2. Show the delivered-revenue view and describe how it keeps the revenue definition consistent.
3. Walk through the monthly trend query: aggregate by month, then use `LAG` to compare against the previous month.
4. Explain how `LEFT JOIN` identifies customers without delivered orders, including customers with no orders at all.
5. Mention that the sample is intentionally small and synthetic; the same query patterns scale to real transaction tables.

## Notes

This is an independent practice project and is not affiliated with Cognizant. Before submitting it as proof of work, read the queries, run them locally, and be ready to explain the metric definition and results in your own words.


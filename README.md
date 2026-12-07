# Customer Cohort Retention Analysis: Olist E-commerce (SQL)

## Business Problem

> The marketing team wants to know how many first-time customers come back, when they drop off, and which customer groups are most likely to return, so retention campaigns can be timed and targeted.

## Dataset

[Olist Brazilian E-Commerce Public Dataset](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle). Tables used: `customers`, `orders`, `order_items`, `order_payments`.

**Tools:** PostgreSQL 19, pgAdmin 4, Excel (pivot table and heatmap).

## Approach

1. **Load data** into PostgreSQL with primary and foreign keys.
2. **Clean data**
   - Kept only `delivered` orders (96,478 of 99,441 orders).
   - Used `customer_unique_id` instead of `customer_id`. In Olist, `customer_id` changes with every order, so using it would make every customer look like a one-time buyer. There are 99,441 `customer_id` values but only 96,096 real people.
3. **Build three SQL views**
   - `clean_orders`: delivered orders joined to the real customer.
   - `customer_cohort`: each customer's first-purchase month (their cohort).
   - `cohort_activity`: every order labelled with months since the cohort month.
4. **Calculate retention**: for each cohort, the share of customers who ordered again in month 1, 2, 3, and so on.
5. **Deep dive**: repeat-purchase rate by state and by payment type.
6. **Visualize** the retention grid as a heatmap in Excel.

All queries are in [`olist_cohort_retention.sql`](olist_cohort_retention.sql).

## Heatmap

![Cohort retention heatmap](heatmap.png)

Each row is a cohort (month of first purchase), each column is months since that purchase, and each cell is the percentage of the cohort that ordered again. Cohorts from 2017 onward are shown; 2016 cohorts are too small to be reliable.

## Key Findings

1. **Retention is very low.** Of about 93,358 customers with a delivered order, only 421 (about 0.45%) ordered again in the month right after their first purchase. Month 2 had 273 and month 3 had 192 active customers.
2. **Most returns happen in month 1.** Month 1 is the strongest column in the heatmap (roughly 0.2% to 0.7% by cohort), then retention falls and stays near zero.
3. **Repeat purchases are rare everywhere.** Across the 17 states with 500+ customers, only 1.67% to 3.50% of customers ordered more than once, and the biggest states (SP, RJ, MG) sit near 3%.
4. **Location has only a small effect.** The large states cluster around 3% (SP 3.14%, RJ 3.31%, MG 2.97%). MT is highest (3.50%, 856 customers) and CE is lowest (1.67%, 1,258 customers), but both rest on small repeat counts (30 and 21 customers), so these gaps should be treated with caution.
5. **Payment type shows small differences.** Credit card and boleto both sit at 2.99%. Voucher is 3.60% and debit card 2.29%, but both groups are small (2,835 and 1,440 customers), so these gaps are not conclusive.
6. **The problem is platform-wide.** No state or payment group retains customers well, which suggests the cause is not one specific segment.

## Limitations

- Retention percentages are below 1%, so small cohorts (like Jan 2017 with 717 customers) swing a lot from just a few customers. Differences between cohorts are mostly noise, not trends.
- Later cohorts have fewer observable months because the data ends in August 2018.
- The repeat rate (customers with more than one order ever) and cohort retention (customers returning in a specific later month) measure different things, so their numbers differ (about 3% vs about 0.45%).
- The payment-type analysis uses each customer's first order and the largest payment on that order.

## Recommendations (hypotheses to test, not proven by this data)

- **Focus on the first 30 days.** Month 1 is where most returns happen, so post-purchase emails or offers in that window are the best place to test.
- **Test voucher or coupon follow-ups.** Voucher users returned slightly more often; an A/B test could show whether incentives really drive repeat purchases.
- **Look at the one-time buyer experience.** Combining this analysis with review scores and delivery times (available in other Olist tables) is the next step to see why customers do not return.

## Possible Next Steps

- Add review score and delivery delay to see if bad experiences reduce repeat purchases.
- Break retention down by product category.
- Build the heatmap in Power BI or Tableau as an interactive dashboard.

## How to Reproduce

1. Download the dataset from Kaggle and extract the CSVs.
2. Create a PostgreSQL database and run the schema section of `olist_cohort_retention.sql`.
3. Import the CSVs in this order: customers, orders, order_items, order_payments.
4. Run the remaining sections in order.

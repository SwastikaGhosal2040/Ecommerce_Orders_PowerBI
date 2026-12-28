# E-commerce Orders Dashboard

**Tool:** Power BI  **Dataset:** [Olist Brazilian E-commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (CC BY-NC-SA 4.0)

A Power BI report on about 100,000 marketplace orders. It covers sales, customers, payments, delivery and sellers, and asks one main question: do late deliveries hurt customer satisfaction?

**Short answer: yes, the link is strong.** Late orders average 2.27 stars, against 4.29 for on-time orders.

![Sales overview](screenshots/1_sales_overview.png)

## Files

| File | What it is |
|---|---|
| [Ecommerce_Dashboard.pbix](Ecommerce_Dashboard.pbix) | The report, with data loaded. Open it in Power BI Desktop |
| [Business_Recommendations.md](Business_Recommendations.md) | Five recommendations with evidence, owner and KPI |
| [Testing_Results.md](Testing_Results.md) | 46 checks against the raw data, plus hypothesis tests |
| [DAX_Measures.dax](DAX_Measures.dax) | Every measure, calculated column and the calendar table |
| [Power_Query.m](Power_Query.m) | Data cleaning code for every table |
| [validate_report.py](validate_report.py) | Script that reruns the checks |
| [model_results.json](model_results.json) | Results queried from the model, used by the script |
| [screenshots](screenshots) | Images of the report pages |

## 1. Business context

An online marketplace wants one report on sales, customer behaviour, payments, delivery and seller quality.

> The original brief describes a 2023 Bangalore mobile-accessories company. Olist is a stand-in with the same kind of order data, and the method works for either.

**Audience:** CEO and category managers, operations and logistics, customer experience, seller success.

**Key questions**
1. How are revenue, orders and average order value (AOV) trending?
2. Which categories and states bring in the most revenue?
3. How do customers pay, and how many come back?
4. How fast are deliveries, how often are they late, and does lateness hurt reviews?
5. How concentrated is revenue among sellers?

## 2. Report pages

### Customers & payments
![Customers and payments](screenshots/2_customers_payments.png)

### Delivery & satisfaction
![Delivery and satisfaction](screenshots/3_delivery_satisfaction.png)

### Sellers
![Sellers](screenshots/4_sellers.png)

### Category details (drill-through)
![Category details](screenshots/5_category_details.png)

**Interactivity**
- Date, State, Category and Payment type slicers, synced across the four main pages
- Right-click a category or seller bar to drill through to its details page
- Hover over a state on the delivery charts for a summary
- "Late delivery story" button on the delivery page, which opens a bookmark

State maps are drawn as bubble charts from built-in coordinates, so they work offline and need no map service.

## 3. Dataset

Download the CSV files from the [Olist dataset on Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce). The report uses these eight files:

| Table | Rows | Role |
|---|---|---|
| `olist_orders_dataset` | 99,441 | Order status and dates |
| `olist_order_items_dataset` | 112,650 | Main fact table: price, freight, product, seller |
| `olist_order_payments_dataset` | 103,886 | Payment type, installments, value |
| `olist_order_reviews_dataset` | 99,224 | Review score, 1 to 5 |
| `olist_customers_dataset` | 99,441 | City and state; `customer_unique_id` is the real person |
| `olist_products_dataset` | 32,951 | Category in Portuguese |
| `olist_sellers_dataset` | 3,095 | Seller city and state |
| `product_category_name_translation` | 71 | Portuguese to English category names |

## 4. Data cleaning (Power Query)

| Step | Detail |
|---|---|
| Types | Dates and prices are read with a fixed locale, so they load the same on any PC |
| English categories | Joined to the translation table. 610 products without a category become "unknown". Two categories missing from the table are named by hand |
| Misspelt columns | `product_name_lenght` and `product_description_lenght` renamed |
| Delivery columns | Delivery Days, Late Flag (delivered after the estimated date), Is Delivered, Delivery Status |
| Reviews | One row per order, average score |
| Payments | One row per order: total value, highest installments, first payment type. This avoids double counting |
| Keys | Long text IDs replaced by whole-number keys to keep the file small. `orders[person_key]` stands for `customer_unique_id` |

**Model:** star schema. `order_items` links to `products`, `sellers` and `orders`. `orders` links to `customers` and `Calendar`. `payments_order` and `reviews_order` link one-to-one to `orders`.

Cards show the full data. Trend charts use January 2017 to August 2018, because the first and last months are incomplete.

## 5. Findings

1. **Size:** R$13.59 M revenue plus R$2.25 M freight from 99,441 orders. AOV is R$136.68 over all orders, or R$137.75 over the orders that contain items.
2. **Growth:** January to August revenue grew 2.4 times from 2017 to 2018. November 2017 was the top month, with 7,544 orders.
3. **Top categories:** health and beauty (R$1.26 M), watches and gifts (R$1.21 M), bed, bath and table (R$1.04 M).
4. **Geography:** São Paulo brings in 38% of revenue. With Rio de Janeiro and Minas Gerais it is 63%.
5. **Payments:** 77% of orders are paid by credit card, in 3.5 installments on average. Boleto covers 20%.
6. **Repeat customers:** only 3.1% ordered more than once.
7. **Delivery:** 12.1 days on average, and 6.8% arrive late. São Paulo waits 8 days, the far north 26 to 29.
8. **Late orders and reviews:** 62% of late orders get 1-2 stars, against 9% of on-time ones.
9. **Sellers:** the top 10% earn 67.5% of revenue.

## 6. Recommendations

1. Fix late deliveries first, starting with the worst states
2. Bring customers back with a second-order offer
3. Prepare stock, carriers and support for Black Friday
4. Grow beyond São Paulo
5. Protect the top sellers

Details are in [Business_Recommendations.md](Business_Recommendations.md).

## 7. Refreshing the data

The report opens with its data already loaded. To refresh it:

1. Download the CSV files from the link in section 3 into one folder.
2. In Power BI Desktop, choose **Transform data > Edit parameters**.
3. Set `DataFolder` to that folder, ending with a backslash.
4. Select **Refresh**.

## License

Code is under the [MIT License](LICENSE). The Olist data has its own license, CC BY-NC-SA 4.0.

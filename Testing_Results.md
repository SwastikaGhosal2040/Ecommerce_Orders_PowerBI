# Testing results

The report was checked against the raw Olist CSV files. **All 46 checks pass.**

`validate_report.py` rebuilds each number from the CSV files with pandas. It then compares it with `model_results.json`, which holds the results queried from the Power BI model with DAX.

```
python validate_report.py <data folder> model_results.json
```

## A. Report validation

| Check | Raw data | Power BI model | Result |
|---|---|---|---|
| Revenue | 13,591,643.7000 | 13,591,643.7000 | Pass |
| Freight | 2,251,909.5400 | 2,251,909.5400 | Pass |
| Orders | 99,441 | 99,441 | Pass |
| AOV | 136.6805 | 136.6805 | Pass |
| Customers | 96,096 | 96,096 | Pass |
| Repeat Customers | 2,997 | 2,997 | Pass |
| Repeat Rate | 0.0312 | 0.0312 | Pass |
| Cancel % | 0.0124 | 0.0124 | Pass |
| Payment Value | 16,008,872.1200 | 16,008,872.1200 | Pass |
| Avg Card Installments | 3.5093 | 3.5093 | Pass |
| Delivered Orders | 96,470 | 96,470 | Pass |
| Late Orders | 6,534 | 6,534 | Pass |
| Late % | 0.0677 | 0.0677 | Pass |
| Avg Delivery Days | 12.0936 | 12.0936 | Pass |
| Avg Review | 4.0868 | 4.0868 | Pass |
| Avg Review Late | 2.2718 | 2.2718 | Pass |
| Avg Review On Time | 4.2906 | 4.2906 | Pass |
| Low Review % | 0.1464 | 0.1464 | Pass |
| Active Sellers | 3,095 | 3,095 | Pass |
| Top 10% Seller Share | 0.6749 | 0.6749 | Pass |
| Row count: orders | 99,441 | 99,441 | Pass |
| Row count: order_items | 112,650 | 112,650 | Pass |
| Row count: payments_order | 99,440 | 99,440 | Pass |
| Row count: reviews_order | 98,673 | 98,673 | Pass |
| Row count: customers | 99,441 | 99,441 | Pass |
| Row count: products | 32,951 | 32,951 | Pass |
| Row count: sellers | 3,095 | 3,095 | Pass |
| Row count: unknown | 610 | 610 | Pass |
| Revenue by category | 74 groups | all match | Pass |
| Orders by category | 74 groups | all match | Pass |
| Average review by category | 74 groups | all match | Pass |
| Late % by category | 74 groups | all match | Pass |
| Category totals add up to grand total | 13,591,643.7000 | 13,591,643.7000 | Pass |
| Revenue by state | 27 groups | all match | Pass |
| Orders by state | 27 groups | all match | Pass |
| Average delivery days by state | 27 groups | all match | Pass |
| Late % by state | 27 groups | all match | Pass |
| Revenue by month | 24 groups | all match | Pass |
| Orders by month | 25 groups | all match | Pass |
| Customers by month | 25 groups | all match | Pass |
| Revenue by payment type | 4 groups | all match | Pass |
| No fan-out: payment types add up to Revenue | 13,591,643.7000 | 13,591,643.7000 | Pass |
| Spot check, 3 orders: revenue | 3 groups | all match | Pass |
| Spot check, 3 orders: payment | 3 groups | all match | Pass |
| Spot check, 3 orders: review | 3 groups | all match | Pass |
| Spot check, 3 orders: delivery days | 3 groups | all match | Pass |

The three orders in the spot check were compared on revenue, payment, review and delivery days:
`e481f51cbdc54678b7cc49136f2d6af7`, `53cdb2fc8bc7dce0b6741e2150273451`, `47770eb9100c2d0c44946d9cf07ec65d`.

## B. Hypothesis tests

| Null hypothesis | Result | Decision |
|---|---|---|
| Review score is the same for late and on-time deliveries | 2.27 vs 4.29, Welch t = -100.7, p < 0.001 | Reject |
| Delivery time is the same in every state | From 8.3 days (SP) to 29.0 days (RR), ANOVA F = 781.8, p < 0.001 | Reject |
| Same test without assuming normal data | Kruskal-Wallis H = 24,079, p < 0.001 | Reject |

These tests show strong differences. They do not prove that lateness alone causes low reviews.

## C. Interaction checks in Power BI Desktop

| Check | Result |
|---|---|
| Clicking February 2018 on the trend chart filters the page to 6,728 orders | Works |
| Drill-through from a category bar to Category details | Works |
| Drill-through from a seller bar to Seller details | Works |
| State tooltip on the delivery charts | Works |
| "Late delivery story" button | Works |

Slicer results were tested through DAX queries grouped by state, category, month and payment type, not by clicking each slicer value.

## Problems found and fixed

| Problem | Fix |
|---|---|
| Late % was blank instead of 0% for categories with no late orders | The measure now returns 0% |
| Average review by seller took 49 seconds to calculate | Rewritten to work from order items: 0.07 seconds, same values |
| Cities with the same name in different states were grouped together | The table now uses city and state |

"""Checks the Power BI report against the raw Olist CSV files and runs the hypothesis tests.

Usage:  python validate_report.py <data folder> [model_results.json]

The optional JSON holds results queried from the Power BI model with DAX. With it, every
number is compared with the model. Without it, the script prints the expected values.
Needs: pandas, scipy
"""
import json
import sys

import pandas as pd
from scipy import stats

data = sys.argv[1].rstrip("\\/") + "/"
model = json.load(open(sys.argv[2], encoding="utf-8")) if len(sys.argv) > 2 else None


def read(name, **kw):
    return pd.read_csv(f"{data}{name}.csv", **kw)


dates = ["order_purchase_timestamp", "order_delivered_customer_date", "order_estimated_delivery_date"]
orders = read("olist_orders_dataset", parse_dates=dates)
items = read("olist_order_items_dataset")
pay = read("olist_order_payments_dataset").sort_values(["order_id", "payment_sequential"])
reviews = read("olist_order_reviews_dataset")
customers = read("olist_customers_dataset")
products = read("olist_products_dataset")
sellers = read("olist_sellers_dataset")
names = read("product_category_name_translation")

# Same shaping as Power Query
review = reviews.groupby("order_id").review_score.mean()
payment = pay.groupby("order_id").agg(value=("payment_value", "sum"), inst=("payment_installments", "max"), type=("payment_type", "first"))
o = orders.merge(customers, on="customer_id").set_index("order_id")
o["review"], o["ptype"], o["inst"], o["paid"] = review, payment.type, payment.inst, payment.value
o["days"] = (o.order_delivered_customer_date - o.order_purchase_timestamp).dt.days
done = o[(o.order_status == "delivered") & o.order_delivered_customer_date.notna()].copy()
done["late"] = done.order_delivered_customer_date.dt.normalize() > done.order_estimated_delivery_date
products = products.merge(names, how="left", on="product_category_name")
products["cat"] = products.product_category_name_english.fillna(products.product_category_name).fillna("unknown")
products["cat"] = products["cat"].replace("portateis_cozinha_e_preparadores_de_alimentos", "portable_kitchen_food_processors")
items = items.merge(products[["product_id", "cat"]], on="product_id")
items["state"] = items.order_id.map(o.customer_state)
items["ptype"] = items.order_id.map(o.ptype)
items["month"] = items.order_id.map(o.order_purchase_timestamp.dt.strftime("%Y-%m"))
per_person = o.groupby("customer_unique_id").size()
by_seller = items.groupby("seller_id").price.sum().sort_values(ascending=False)
top10 = by_seller.head(len(sellers) // 10).sum() / by_seller.sum()
late, ontime = done[done.late].review.dropna(), done[~done.late].review.dropna()

expected = {
    "Revenue": items.price.sum(), "Freight": items.freight_value.sum(), "Orders": len(o),
    "AOV": items.price.sum() / len(o), "Customers": len(per_person),
    "Repeat Customers": (per_person > 1).sum(), "Repeat Rate": (per_person > 1).mean(),
    "Cancel %": o.order_status.isin(["canceled", "unavailable"]).mean(), "Payment Value": pay.payment_value.sum(),
    "Avg Card Installments": o[o.ptype == "credit_card"].inst.mean(),
    "Delivered Orders": len(done), "Late Orders": done.late.sum(), "Late %": done.late.mean(),
    "Avg Delivery Days": done.days.mean(), "Avg Review": o.review.mean(),
    "Avg Review Late": late.mean(), "Avg Review On Time": ontime.mean(),
    "Low Review %": (review <= 2).mean(), "Active Sellers": items.seller_id.nunique(), "Top 10% Seller Share": top10,
}
fails = 0


def check(name, exp, act, tol=1e-6):
    global fails
    ok = abs(float(exp) - float(act)) <= tol * max(1, abs(float(exp)))
    fails += not ok
    print(f"{'PASS' if ok else 'FAIL'}  {name:<46} expected {float(exp):>16,.4f}  model {float(act):>16,.4f}")


def group(name, exp, rows, key, col, tol=1e-6):
    """Compares a grouped result, ignoring empty groups on either side."""
    global fails
    act = {r[key]: r[col] for r in rows if r[col] is not None and r[key] is not None}
    exp = {k: v for k, v in exp.items() if v == v and k is not None}
    bad = [k for k in exp if k not in act or abs(exp[k] - act[k]) > tol * max(1, abs(exp[k]))] + [k for k in act if k not in exp]
    fails += bool(bad)
    print(f"{'PASS' if not bad else 'FAIL'}  {name:<46} {len(exp)} groups compared{'' if not bad else ', mismatch: ' + str(bad[:5])}")


if model is None:
    for k, v in expected.items():
        print(f"{k:<24}{v:>18,.4f}")
else:
    print("A. Report validation (raw CSV vs Power BI model)\n")
    first = lambda k: model[k][0] if isinstance(model[k], list) else model[k]
    for k, v in expected.items():
        check(k, v, first("totals")[k])
    r = first("rows")
    for t, n in dict(orders=len(orders), order_items=len(items), payments_order=len(payment), reviews_order=len(review),
                     customers=len(customers), products=len(products), sellers=len(sellers), unknown=(products["cat"] == "unknown").sum()).items():
        check(f"Row count: {t}", n, r[t])
    label = lambda s: s.replace("_", " ").title()
    g = items.assign(c=items["cat"].map(label))
    group("Revenue by category", g.groupby("c").price.sum(), model["category"], "Category", "Revenue")
    group("Orders by category", g.groupby("c").order_id.nunique(), model["category"], "Category", "Orders")
    once = g.drop_duplicates(["order_id", "c"])
    group("Average review by category", once.assign(r=once.order_id.map(review)).groupby("c").r.mean(), model["category"], "Category", "AvgReview")
    group("Late % by category", once[once.order_id.isin(done.index)].assign(l=lambda d: d.order_id.map(done.late).astype(float)).groupby("c").l.mean(), model["category"], "Category", "LatePct")
    check("Category totals add up to grand total", items.price.sum(), sum(x["Revenue"] or 0 for x in model["category"]))
    group("Revenue by state", items.groupby("state").price.sum(), model["state"], "State", "Revenue")
    group("Orders by state", o.groupby("customer_state").size(), model["state"], "State", "Orders")
    group("Average delivery days by state", done.groupby("customer_state").days.mean(), model["state"], "State", "Days")
    group("Late % by state", done.groupby("customer_state").late.mean(), model["state"], "State", "LatePct")
    group("Revenue by month", items.groupby("month").price.sum(), model["month"], "YearMonth", "Revenue")
    group("Orders by month", o.groupby(o.order_purchase_timestamp.dt.strftime("%Y-%m")).size(), model["month"], "YearMonth", "Orders")
    group("Customers by month", o.groupby(o.order_purchase_timestamp.dt.strftime("%Y-%m")).customer_unique_id.nunique(), model["month"], "YearMonth", "Customers")
    pt = dict(credit_card="Credit card", boleto="Boleto", voucher="Voucher", debit_card="Debit card", not_defined="Not defined")
    group("Revenue by payment type", items.groupby(items.ptype.map(pt)).price.sum(), model["paytype"], "payment_type", "Revenue")
    check("No fan-out: payment types add up to Revenue", items.price.sum(), sum(x["Revenue"] or 0 for x in model["paytype"]))
    group("Spot check, 3 orders: revenue", items[items.order_id.isin([x["order_id"] for x in model["spot"]])].groupby("order_id").price.sum(), model["spot"], "order_id", "Revenue")
    group("Spot check, 3 orders: payment", {x["order_id"]: o.paid[x["order_id"]] for x in model["spot"]}, model["spot"], "order_id", "Payment")
    group("Spot check, 3 orders: review", {x["order_id"]: o.review[x["order_id"]] for x in model["spot"]}, model["spot"], "order_id", "Review")
    group("Spot check, 3 orders: delivery days", {x["order_id"]: o.days[x["order_id"]] for x in model["spot"]}, model["spot"], "order_id", "Days")

print("\nB. Hypothesis tests\n")
t = stats.ttest_ind(late, ontime, equal_var=False)
print(f"Review score, late vs on time: {late.mean():.2f} vs {ontime.mean():.2f}, Welch t = {t.statistic:.1f}, p = {t.pvalue:.3g}")
print(f"  1-2 star share: late {(late <= 2).mean():.1%}, on time {(ontime <= 2).mean():.1%}")
f = stats.f_oneway(*[d.days for _, d in done.groupby("customer_state")])
s = done.groupby("customer_state").days.mean()
print(f"Delivery days across 27 states: fastest {s.idxmin()} {s.min():.1f}, slowest {s.idxmax()} {s.max():.1f}, ANOVA F = {f.statistic:.1f}, p = {f.pvalue:.3g}")
k = stats.kruskal(*[d.days for _, d in done.groupby("customer_state")])
print(f"  Kruskal-Wallis (no normality assumption): H = {k.statistic:.0f}, p = {k.pvalue:.3g}")
if model is not None:
    print(f"\nFailed checks: {fails}")
    sys.exit(bool(fails))

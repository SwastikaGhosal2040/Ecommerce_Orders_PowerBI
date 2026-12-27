// Ecommerce_Dashboard.pbix : Power Query (M)
// Set DataFolder to the folder holding the Olist CSV files. It must end with a backslash.

// ===== DataFolder (parameter) =====
"C:\Users\Public\Ecommerce_Orders_PowerBI\data\"

// ===== OrderKeys (helper, not loaded) =====
// Maps each order_id to a compact integer key (keeps the .pbix small).
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_orders_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Keep = Table.SelectColumns(Headers, {"order_id"}),
    Indexed = Table.AddIndexColumn(Keep, "order_key", 1, 1, Int64.Type)
in
    Indexed

// ===== CustomerKeys (helper, not loaded) =====
// One row per customer_id, with a key for the order-level customer and one for the real person.
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_customers_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Indexed = Table.AddIndexColumn(Headers, "customer_key", 1, 1, Int64.Type),
    People = Table.AddIndexColumn(Table.Distinct(Table.SelectColumns(Headers, {"customer_unique_id"})), "person_key", 1, 1, Int64.Type),
    Joined = Table.NestedJoin(Indexed, {"customer_unique_id"}, People, {"customer_unique_id"}, "p", JoinKind.LeftOuter),
    Expanded = Table.ExpandTableColumn(Joined, "p", {"person_key"})
in
    Expanded

// ===== ProductKeys (helper, not loaded) =====
// Maps each product_id to a compact integer key.
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_products_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Indexed = Table.AddIndexColumn(Table.SelectColumns(Headers, {"product_id"}), "product_key", 1, 1, Int64.Type)
in
    Indexed

// ===== States (helper, not loaded) =====
// Brazilian states: name, region and approximate centre point (used by the bubble maps).
let
    Source = #table(
        type table [state = text, state_name = text, region = text, lat = number, lng = number],
        {
            {"AC", "Acre", "North", -9.1, -70.5}, {"AL", "Alagoas", "Northeast", -9.6, -36.6},
            {"AM", "Amazonas", "North", -4.2, -64.7}, {"AP", "Amapá", "North", 1.4, -51.8},
            {"BA", "Bahia", "Northeast", -12.5, -41.7}, {"CE", "Ceará", "Northeast", -5.2, -39.5},
            {"DF", "Distrito Federal", "Central-West", -15.8, -47.8}, {"ES", "Espírito Santo", "Southeast", -19.6, -40.7},
            {"GO", "Goiás", "Central-West", -16.0, -49.6}, {"MA", "Maranhão", "Northeast", -5.1, -45.3},
            {"MG", "Minas Gerais", "Southeast", -18.5, -44.6}, {"MS", "Mato Grosso do Sul", "Central-West", -20.3, -54.8},
            {"MT", "Mato Grosso", "Central-West", -12.9, -55.9}, {"PA", "Pará", "North", -4.0, -53.1},
            {"PB", "Paraíba", "Northeast", -7.1, -36.8}, {"PE", "Pernambuco", "Northeast", -8.3, -38.0},
            {"PI", "Piauí", "Northeast", -7.4, -43.0}, {"PR", "Paraná", "South", -24.6, -51.6},
            {"RJ", "Rio de Janeiro", "Southeast", -22.2, -42.7}, {"RN", "Rio Grande do Norte", "Northeast", -5.8, -36.7},
            {"RO", "Rondônia", "North", -10.9, -62.8}, {"RR", "Roraima", "North", 2.1, -61.4},
            {"RS", "Rio Grande do Sul", "South", -29.8, -53.3}, {"SC", "Santa Catarina", "South", -27.2, -50.5},
            {"SE", "Sergipe", "Northeast", -10.6, -37.4}, {"SP", "São Paulo", "Southeast", -22.3, -48.7},
            {"TO", "Tocantins", "North", -10.2, -48.3}
        })
in
    Source

// ===== orders =====
// Order header, one row per order. All 8 statuses are kept so the cancellation rate can be calculated.
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_orders_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Indexed = Table.AddIndexColumn(Headers, "order_key", 1, 1, Int64.Type),
    Blanks = Table.ReplaceValue(Indexed, "", null, Replacer.ReplaceValue, {"order_delivered_customer_date"}),
    Types = Table.TransformColumnTypes(Blanks, {{"order_purchase_timestamp", type datetime}, {"order_delivered_customer_date", type datetime}, {"order_estimated_delivery_date", type datetime}}, "en-US"),
    IsDelivered = Table.AddColumn(Types, "Is Delivered", each [order_status] = "delivered", type logical),
    DeliveryDays = Table.AddColumn(IsDelivered, "Delivery Days", each if [order_delivered_customer_date] = null then null else Duration.Days([order_delivered_customer_date] - [order_purchase_timestamp]), Int64.Type),
    LateFlag = Table.AddColumn(DeliveryDays, "Late Flag", each if [order_delivered_customer_date] = null then null else Date.From([order_delivered_customer_date]) > Date.From([order_estimated_delivery_date]), type logical),
    Status = Table.AddColumn(LateFlag, "Delivery Status", each if not [Is Delivered] or [Late Flag] = null then "Not delivered" else if [Late Flag] then "Late" else "On time", type text),
    Dates = Table.TransformColumns(Status, {{"order_purchase_timestamp", DateTime.Date, type date}, {"order_delivered_customer_date", each if _ = null then null else DateTime.Date(_), type nullable date}, {"order_estimated_delivery_date", DateTime.Date, type date}}),
    Joined = Table.NestedJoin(Dates, {"customer_id"}, CustomerKeys, {"customer_id"}, "c", JoinKind.LeftOuter),
    Expanded = Table.ExpandTableColumn(Joined, "c", {"customer_key", "person_key"}),
    Renamed = Table.RenameColumns(Expanded, {{"order_purchase_timestamp", "purchase_date"}, {"order_delivered_customer_date", "delivered_date"}, {"order_estimated_delivery_date", "estimated_date"}}),
    Final = Table.SelectColumns(Renamed, {"order_key", "order_id", "customer_key", "person_key", "order_status", "purchase_date", "delivered_date", "estimated_date", "Delivery Days", "Late Flag", "Is Delivered", "Delivery Status"})
in
    Final

// ===== order_items =====
// Main fact table, one row per item in an order.
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_order_items_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Types = Table.TransformColumnTypes(Headers, {{"order_item_id", Int64.Type}, {"price", Currency.Type}, {"freight_value", Currency.Type}}, "en-US"),
    JoinOrders = Table.ExpandTableColumn(Table.NestedJoin(Types, {"order_id"}, OrderKeys, {"order_id"}, "o", JoinKind.LeftOuter), "o", {"order_key"}),
    JoinProducts = Table.ExpandTableColumn(Table.NestedJoin(JoinOrders, {"product_id"}, ProductKeys, {"product_id"}, "p", JoinKind.LeftOuter), "p", {"product_key"}),
    JoinSellers = Table.ExpandTableColumn(Table.NestedJoin(JoinProducts, {"seller_id"}, sellers, {"seller_id"}, "s", JoinKind.LeftOuter), "s", {"seller_key"}),
    Final = Table.SelectColumns(JoinSellers, {"order_key", "order_item_id", "product_key", "seller_key", "price", "freight_value"})
in
    Final

// ===== payments_order =====
// Payments grouped to one row per order, which avoids 1:many fan-out.
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_order_payments_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Types = Table.TransformColumnTypes(Headers, {{"payment_sequential", Int64.Type}, {"payment_installments", Int64.Type}, {"payment_value", Currency.Type}}, "en-US"),
    Sorted = Table.Buffer(Table.Sort(Types, {{"order_id", Order.Ascending}, {"payment_sequential", Order.Ascending}})),
    Grouped = Table.Group(Sorted, {"order_id"}, {
        {"payment_value", each List.Sum([payment_value]), Currency.Type},
        {"installments", each List.Max([payment_installments]), Int64.Type},
        {"payment_type_raw", each List.First([payment_type]), type text}}),
    Label = Table.AddColumn(Grouped, "payment_type", each Record.FieldOrDefault([credit_card = "Credit card", boleto = "Boleto", voucher = "Voucher", debit_card = "Debit card"], [payment_type_raw], "Not defined"), type text),
    Joined = Table.ExpandTableColumn(Table.NestedJoin(Label, {"order_id"}, OrderKeys, {"order_id"}, "o", JoinKind.LeftOuter), "o", {"order_key"}),
    Final = Table.SelectColumns(Joined, {"order_key", "payment_value", "installments", "payment_type"})
in
    Final

// ===== reviews_order =====
// Reviews grouped to one row per order (average score; a few orders have 2 or 3 reviews).
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_order_reviews_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Keep = Table.SelectColumns(Headers, {"order_id", "review_score"}),
    Types = Table.TransformColumnTypes(Keep, {{"review_score", Int64.Type}}, "en-US"),
    Grouped = Table.Group(Types, {"order_id"}, {{"review_score", each List.Average([review_score]), type number}}),
    Stars = Table.AddColumn(Grouped, "Stars", each Number.Round([review_score], 0, RoundingMode.AwayFromZero), Int64.Type),
    Joined = Table.ExpandTableColumn(Table.NestedJoin(Stars, {"order_id"}, OrderKeys, {"order_id"}, "o", JoinKind.LeftOuter), "o", {"order_key"}),
    Final = Table.SelectColumns(Joined, {"order_key", "review_score", "Stars"})
in
    Final

// ===== customers =====
// One row per customer_id (Olist issues a new one per order); the real person is orders[person_key].
let
    Source = CustomerKeys,
    Joined = Table.ExpandTableColumn(Table.NestedJoin(Source, {"customer_state"}, States, {"state"}, "s", JoinKind.LeftOuter), "s", {"state_name", "region", "lat", "lng"}),
    City = Table.TransformColumns(Joined, {{"customer_city", Text.Proper, type text}}),
    Renamed = Table.RenameColumns(City, {{"customer_city", "City"}, {"customer_state", "State"}, {"state_name", "State Name"}, {"region", "Region"}}),
    CityState = Table.AddColumn(Renamed, "City and State", each [City] & ", " & [State], type text),
    Final = Table.SelectColumns(CityState, {"customer_key", "City", "City and State", "State", "State Name", "Region", "lat", "lng"})
in
    Final

// ===== products =====
// Product dimension with English category names.
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_products_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Indexed = Table.AddIndexColumn(Headers, "product_key", 1, 1, Int64.Type),
    FixNames = Table.RenameColumns(Indexed, {{"product_name_lenght", "product_name_length"}, {"product_description_lenght", "product_description_length"}}),
    Blanks = Table.ReplaceValue(FixNames, "", null, Replacer.ReplaceValue, {"product_category_name", "product_name_length", "product_description_length", "product_weight_g"}),
    Types = Table.TransformColumnTypes(Blanks, {{"product_name_length", Int64.Type}, {"product_description_length", Int64.Type}, {"product_weight_g", Int64.Type}}, "en-US"),
    Translation = Table.PromoteHeaders(Csv.Document(File.Contents(DataFolder & "product_category_name_translation.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]), [PromoteAllScalars = true]),
    Merged = Table.ExpandTableColumn(Table.NestedJoin(Types, {"product_category_name"}, Translation, {"product_category_name"}, "t", JoinKind.LeftOuter), "t", {"product_category_name_english"}),
    // Two categories (13 products) are missing from the translation file, so they are named here.
    English = Table.AddColumn(Merged, "category_en", each if [product_category_name] = null then "unknown" else if [product_category_name_english] <> null then [product_category_name_english] else if [product_category_name] = "portateis_cozinha_e_preparadores_de_alimentos" then "portable_kitchen_food_processors" else [product_category_name], type text),
    Label = Table.AddColumn(English, "Category", each Text.Proper(Text.Replace([category_en], "_", " ")), type text),
    Final = Table.SelectColumns(Label, {"product_key", "category_en", "Category", "product_name_length", "product_description_length", "product_weight_g"})
in
    Final

// ===== sellers =====
// Seller dimension.
let
    Source = Csv.Document(File.Contents(DataFolder & "olist_sellers_dataset.csv"), [Delimiter = ",", Encoding = 65001, QuoteStyle = QuoteStyle.Csv]),
    Headers = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    Label = Table.AddColumn(Headers, "Seller", each Text.Start([seller_id], 8), type text),
    City = Table.TransformColumns(Label, {{"seller_city", Text.Proper, type text}}),
    Renamed = Table.RenameColumns(City, {{"seller_city", "Seller City"}, {"seller_state", "Seller State"}}),
    Indexed = Table.AddIndexColumn(Renamed, "seller_key", 1, 1, Int64.Type),
    Final = Table.SelectColumns(Indexed, {"seller_key", "seller_id", "Seller", "Seller City", "Seller State"})
in
    Final


# 🛒 Superstore Sales Revenue & Profitability Analysis (Excel, SQL & Power BI)

An end-to-end data analytics project combining **Microsoft Excel**, **MySQL**, and **Power BI** to audit, clean, analyze, and visualize **1,500+ retail transactions (2023–2025)** uncovering regional growth trends, product profitability drivers, and the exact discount threshold where orders turn unprofitable.

### Page 1 - Superstore Revenue & Profitability Overview
Dashboard Preview:

<img width="1322" height="742" alt="image" src="https://github.com/user-attachments/assets/469d063a-bc0b-4cd4-93e9-945e0ea28888" />


## Table of Contents
- [Project Overview](#project-overview)
- [Business Questions Answered](#business-questions-answered)
- [Dataset & Multi-Tool Workflow](#dataset--multi-tool-workflow)
- [Data Cleaning & Preparation (Excel & MySQL)](#data-cleaning--preparation-excel--mysql)
- [Exploratory Data Analysis & SQL Techniques](#exploratory-data-analysis--sql-techniques)
- [Power BI Data Modeling & DAX Measures](#power-bi-data-modeling--dax-measures)
- [Key Insights & Findings](#key-insights--findings)
- [Actionable Business Recommendations](#actionable-business-recommendations)
- [Limitations](#limitations)

---

## Project Overview
Retail leadership needed visibility into why net profits were shrinking despite steady order volumes across US regions. Using a raw, messy retail dataset of **1,518 order records**, I executed a full multi-tool analytics pipeline performing initial data profiling in **Excel**, cleaning and querying the dataset in **MySQL**, and building a **2-page interactive executive dashboard in Power BI** to pinpoint profit leakages and establish clear discounting guardrails.

---

## Business Questions Answered
1. What are the company's total orders, units sold, total revenue, net profit, profit margin, and average shipping time?
2. Which US regions and product categories generate the highest revenue and profit margins?
3. At what discount percentage do retail orders stop generating profit and start losing money?
4. Which specific product sub-categories generate the highest net profit, and which ones lag behind?
5. How have annual revenue and net profit trended year-over-year across the 3-year period?

---

## Dataset & Multi-Tool Workflow
* **Dataset:** Superstore Retail Sales Dataset (`1,518` raw records → `1,500` clean unique records across `21` columns, ranging **2023–2025**).
* **Repository Files:**
  * `Superstore_Sales_Raw.csv` — Raw dataset before cleaning
  * `Superstore_Sales_audit.csv` — Initial Excel data quality audit and helper columns.
  * `Superstore_sales cleaned .csv` — Final SQL-cleaned dataset feeding Power BI
  * `superstore_sales .sql` — Complete MySQL data cleaning script and exploratory SQL analysis queries.
  * `Superstore Sales bi.pbix` — Interactive 2-page Power BI report.
---

## Data Cleaning & Preparation (Excel & MySQL)
1. **Initial Audit & Staging Schema Ingestion:** Profiled the raw CSV in **Excel** to log formatting issues and missing values . Created a `TEXT` staging table in **MySQL** with column headers so all **1,518 raw rows** ingested cleanly without dropping records containing `$` currency strings or blank fields.
2. **Deduplication (`ROW_NUMBER()`):** Identified and removed **18 duplicate records** partitioned by `Order_ID`, `Product_ID`, `Sales`, and `Quantity`, leaving **1,500 unique transactions**.
3. **Date Standardization:** Parsed three inconsistent date formats (`YYYY/MM/DD`, `DD-MM-YYYY`, and `MM/DD/YYYY`) across `Order_Date` and `Ship_Date` using `SUBSTRING_INDEX()` and `STR_TO_DATE()`, then converted both columns to proper `DATE` data types.
4. **Currency & Accounting Loss Cleanup:** Stripped `$` and `,` characters from `Sales` and `Profit`, and converted accounting parentheses `($XX.XX)` into negative numbers (`-XX.XX`) before casting both columns to `DECIMAL(10, 2)` preserving all loss-making transactions.
5. **Missing Value Imputation (Self-Joins):**
   * **Profit (`48` blank rows):** Calculated average profit margins (`Profit / Sales`) grouped by `(Sub_Category, Discount)` from populated rows and applied those benchmark margins (`Sales * avg_margin`) to fill missing `Profit` entries.
   * **Postal Code (`150` blank rows):** Backfilled `31` zip codes via a `City + State` self-join and populated the remaining `119` Burlington, Vermont rows with `05401`after research .
6. **Text, Typo & Quantity Standardization:** Trimmed whitespace, standardized casing on `Ship_Mode` and `Segment`, corrected `'Californa'` → `'California'`, unified `'New York'` → `'New York City'`, fixed **28 negative `Quantity` entries**, and applied Title Case to `Customer_Name` in **Power Query**.

---

## Exploratory Data Analysis & SQL Techniques
In MySQL, I wrote structured analytical queries using:
* **Aggregations & Ratio Metrics:** `SUM()`, `COUNT(DISTINCT ...)`, `AVG()`, and `DATEDIFF()` for headline KPIs and shipping speed.
* **Conditional Tiering (`CASE WHEN`):** Segmented discounts into four tiers (`0%`, `1%–20%`, `21%–30%`, and `Above 30%`) to isolate the exact profitability break-even point.
* **Window Functions (`RANK()` & `LAG()` with CTEs):** Ranked all product sub-categories by net profit and calculated Year-over-Year (YoY) revenue and profit growth rates from 2023 to 2025.

---

## Power BI Data Modeling & DAX Measures
Connected the cleaned dataset to **Power BI Desktop**, created a `Discount Tier` conditional column in **Power Query**, and built explicit **DAX measures** to drive both report pages:

```dax
Total Revenue = SUM('Superstore_Cleaned'[Sales])

Total Profit = SUM('Superstore_Cleaned'[Profit])

Profit Margin % = DIVIDE([Total Profit], [Total Revenue], 0)

Total Orders = DISTINCTCOUNT('Superstore_Cleaned'[Order_ID])

Loss-Making Orders = CALCULATE([Total Orders], 'Superstore_Cleaned'[Profit] < 0)

Loss-Making Order Rate = DIVIDE([Loss-Making Orders], [Total Orders], 0)

Avg Shipping Days = AVERAGEX('Superstore_Cleaned', DATEDIFF('Superstore_Cleaned'[Order_Date], 'Superstore_Cleaned'[Ship_Date], DAY))
```

! 
### Page 2 - Discount Impact & Product Profitability Analysis
Dashboard Preview:


<img width="1323" height="742" alt="image" src="https://github.com/user-attachments/assets/dd198e89-db8d-4497-868a-df539bc5d52b" />


---

## Key Insights & Findings
1. Across **1,500 orders** there was **8,111 units sold**, and the company generated **\$2,070,248.15 (\$2.07M)** in total revenue and **\$238,676.93 (\$238.68K)** in net profit with an overall **11.53% profit margin** and an average delivery time of **3 days** (`2.57` exact). However, **537 orders (35.8%)** resulted in a net financial loss, driven by an average discount rate of **25.75%**.
2. Year-over-year revenue dipped **-6.69%** in 2024 (`\$714.93K` → `\$667.11K`) before rebounding **+3.17%** in 2025 (`\$688.21K`), whereas net profit declined consecutively by **-2.15%** in 2024 and **-3.27%** in 2025 (`\$81.6K` → `\$77.2K`), signaling margin erosion from aggressive discounting.
3. Orders with **0% discount** generated the highest profits, and sales remained profitable up through **30% discount** (`21%–30%` tier). Once discounts exceeded **30%**, profits collapsed into a total loss of **-$62.93K**.
**Central** led all US regions in both total revenue (**$567,962.05**) and profit margin (**12.83%**), followed by **South** in revenue (**$558,329.15**) and **East** in profit margin (**11.84%**). By category, **Technology** (**$1,223,491.40** revenue; **11.74%** margin) and **Furniture** (**$741,382.00** revenue; **11.29%** margin) drove the vast majority of revenue and profit.
5. **Sub-Category Nuance:** **Phones** (**$71,832.02**), **Machines** (**$63,199.47**), and **Tables** (**$39,340.42**) were the top profit generators—and notably, high-margin items like **Chairs** remained strongly profitable even at a **26% average discount**, whereas **Paper** (**$1,699.80**), **Storage** (**$3,487.10**), and **Binders** (**$6,145.72**) contributed minimal net profit.

---

## Actionable Business Recommendations
1. **Cap Standard Promotional Discounts at 30%:** Implement an automated approval gate for any discount above **30%**, as orders beyond that threshold consistently lose money (**-$62.93K** net loss) and account for the bulk of the company's **35.8% loss-making order rate**.
2. **Adopt Margin-Based Discounting Instead of Flat Storewide Discounts:** Tailor discount limits by product margin—allowing moderate promotions (`20%–26%`) on high-margin items like **Phones**, **Machines**, and **Chairs** while restricting discounts on low-margin **Office Supplies** (**Paper**, **Storage**, **Binders**).
3. **Replicate Central Region Pricing & Bundling Strategies:** Audit promotional strategies in lower-margin regions against the **Central region (12.83% margin)** and bundle low-profit items (**Paper** and **Binders**) with high-margin **Technology** purchases to lift overall order profitability.

---

## Limitations
* **Imputed Missing Profit Records:** Because the raw dataset lacked a wholesale `Cost` (COGS) column, **48 missing `Profit` entries** were statistically imputed using historical average profit margins grouped by `(Sub_Category, Discount)`.

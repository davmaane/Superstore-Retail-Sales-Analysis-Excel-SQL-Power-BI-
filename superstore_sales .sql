
-- Superstore Sales Project 

-- initial audit done in excel 

-- Data Cleaning 

SELECT * FROM superstore_sales.superstore_sales;

-- checking for duplicates
SELECT order_id, COUNT(order_id)
FROM superstore_sales
GROUP BY order_id
HAVING  COUNT(order_id) > 1;
-- 18 duplicates found 


-- Removing duplicates 
SELECT *
FROM (
	SELECT 
		row_id,
		Order_id, 
        ROW_NUMBER() OVER(PARTITION BY Order_ID, Product_ID, Sales, Quantity
		ORDER BY Row_ID) as row_num
	FROM superstore_sales
    ) as duplicates
where row_num > 1;
-- this subquery targets all duplicates ready to be removed


DELETE FROM superstore_sales
WHERE Row_ID in 
	(
    SELECT row_id
    FROM (
		SELECT row_id, 
        ROW_NUMBER() OVER(PARTITION BY Order_ID, Product_ID, Sales, Quantity
		ORDER BY Row_ID) as row_num
        FROM superstore_sales
        ) as duplicates
	where row_num > 1
);
-- 18 duplicates deleted     
    
    
-- fixing date format for both 'Order_date' and 'Ship_date' column
SELECT *
FROM superstore_sales;


SELECT 
    Order_Date AS raw_order_date,
    CASE
        WHEN SUBSTRING_INDEX(Order_Date, '/', 1) REGEXP '^[0-9]{4}$' 
            THEN STR_TO_DATE(Order_Date, '%Y/%m/%d')
        WHEN Order_Date LIKE '%-%' AND CAST(SUBSTRING_INDEX(Order_Date, '-', 1) AS UNSIGNED) > 12 
            THEN STR_TO_DATE(Order_Date, '%d-%m-%Y')
        WHEN Order_Date LIKE '%-%' 
            THEN STR_TO_DATE(Order_Date, '%m-%d-%Y')
        WHEN Order_Date LIKE '%/%' AND CAST(SUBSTRING_INDEX(Order_Date, '/', 1) AS UNSIGNED) > 12 
            THEN STR_TO_DATE(Order_Date, '%d/%m/%Y')
        WHEN Order_Date LIKE '%/%' 
            THEN STR_TO_DATE(Order_Date, '%m/%d/%Y')
        ELSE NULL
    END AS clean_order_date,
    Ship_Date AS raw_ship_date,
    CASE
        WHEN SUBSTRING_INDEX(Ship_Date, '/', 1) REGEXP '^[0-9]{4}$' 
            THEN STR_TO_DATE(Ship_Date, '%Y/%m/%d')
        WHEN Ship_Date LIKE '%-%' AND CAST(SUBSTRING_INDEX(Ship_Date, '-', 1) AS UNSIGNED) > 12 
            THEN STR_TO_DATE(Ship_Date, '%d-%m-%Y')
        WHEN Ship_Date LIKE '%-%' 
            THEN STR_TO_DATE(Ship_Date, '%m-%d-%Y')
        WHEN Ship_Date LIKE '%/%' AND CAST(SUBSTRING_INDEX(Ship_Date, '/', 1) AS UNSIGNED) > 12 
            THEN STR_TO_DATE(Ship_Date, '%d/%m/%Y')
        WHEN Ship_Date LIKE '%/%' 
            THEN STR_TO_DATE(Ship_Date, '%m/%d/%Y')
        ELSE NULL
	END AS clean_ship_date
FROM superstore_sales;
-- looking good



UPDATE superstore_sales
SET 
    Order_Date = CASE
        WHEN SUBSTRING_INDEX(Order_Date, '/', 1) REGEXP '^[0-9]{4}$' THEN STR_TO_DATE(Order_Date, '%Y/%m/%d')
        WHEN Order_Date LIKE '%-%' AND CAST(SUBSTRING_INDEX(Order_Date, '-', 1) AS UNSIGNED) > 12 THEN STR_TO_DATE(Order_Date, '%d-%m-%Y')
        WHEN Order_Date LIKE '%-%' THEN STR_TO_DATE(Order_Date, '%m-%d-%Y')
        WHEN Order_Date LIKE '%/%' AND CAST(SUBSTRING_INDEX(Order_Date, '/', 1) AS UNSIGNED) > 12 THEN STR_TO_DATE(Order_Date, '%d/%m/%Y')
        WHEN Order_Date LIKE '%/%' THEN STR_TO_DATE(Order_Date, '%m/%d/%Y')
        ELSE NULL
    END,
    Ship_Date = CASE
        WHEN SUBSTRING_INDEX(Ship_Date, '/', 1) REGEXP '^[0-9]{4}$' THEN STR_TO_DATE(Ship_Date, '%Y/%m/%d')
        WHEN Ship_Date LIKE '%-%' AND CAST(SUBSTRING_INDEX(Ship_Date, '-', 1) AS UNSIGNED) > 12 THEN STR_TO_DATE(Ship_Date, '%d-%m-%Y')
        WHEN Ship_Date LIKE '%-%' THEN STR_TO_DATE(Ship_Date, '%m-%d-%Y')
        WHEN Ship_Date LIKE '%/%' AND CAST(SUBSTRING_INDEX(Ship_Date, '/', 1) AS UNSIGNED) > 12 THEN STR_TO_DATE(Ship_Date, '%d/%m/%Y')
        WHEN Ship_Date LIKE '%/%' THEN STR_TO_DATE(Ship_Date, '%m/%d/%Y')
        ELSE NULL
    END;
    -- both columns fixed 
    

-- changing data type for the 'order_date' and 'ship_date' columns 
ALTER TABLE superstore_sales
MODIFY COLUMN Order_Date DATE,
MODIFY COLUMN Ship_Date DATE;



-- standardizing 'sales' and 'profit' column 
SELECT sales, profit
from superstore_sales;

SELECT 
	Profit, 
    NULLIF(replace(replace(replace(replace(TRIM(pp), '$', ''), ',', ''),')', ''), '(', ''), '') AS clean_profit
FROM (
SELECT Profit, concat('-', Profit) pp
FROM superstore_sales
WHERE trim(Profit) LIKE '(%') AS TT;

SELECT
	Sales, 
	nullif(replace(replace(trim(sales), '$', ''), ',', ''), '') as clean_sales
FROM superstore_sales;

-- updating the sales column
UPDATE superstore_sales 
set Sales = 	nullif(replace(replace(trim(sales), '$', ''), ',', ''), '') ;

-- updating the profit column
UPDATE superstore_sales
SET Profit = CASE
    WHEN TRIM(Profit) = '' OR Profit IS NULL THEN NULL
    WHEN TRIM(Profit) LIKE '(%' 
        THEN REPLACE(REPLACE(REPLACE(REPLACE(CONCAT('-', TRIM(Profit)), '$', ''), ',', ''), ')', ''), '(', '')
    ELSE REPLACE(REPLACE(TRIM(Profit), '$', ''), ',', '')
END; 


-- doing a quick check
SELECT 
    COUNT(*) AS total_rows,
    COUNT(Sales) AS populated_sales,
    COUNT(Profit) AS populated_profit,
    SUM(CASE WHEN Profit IS NULL THEN 1 ELSE 0 END) AS blank_profit_rows,
    SUM(CASE WHEN Profit < 0 THEN 1 ELSE 0 END) AS loss_making_rows
FROM superstore_sales;


-- =====================================================================
-- IMPUTING MISSING PROFIT VALUES (48 NULL ROWS)
-- Logic: Using a self Join in Calculating the average profit margin (Profit / Sales) for each 
-- (Sub_Category, Discount) tier from populated rows, then applying that 
-- benchmark margin to estimate missing Profit values (Sales * avg_margin).
-- =====================================================================

-- 1. Preview the estimated Profit values before updating the table
SELECT 
    t1.Row_ID,
    t1.Sub_Category,
    t1.Discount,
    t1.Sales,
    ROUND(t1.Sales * t2.avg_margin, 2) AS estimated_profit
FROM superstore_sales t1
JOIN (
    SELECT Sub_Category, Discount, AVG(Profit / Sales) AS avg_margin
    FROM superstore_sales
    WHERE Profit IS NOT NULL AND Sales > 0
    GROUP BY Sub_Category, Discount
) t2
    ON t1.Sub_Category = t2.Sub_Category 
    AND t1.Discount = t2.Discount
WHERE t1.Profit IS NULL;

-- updating
UPDATE superstore_sales t1
JOIN (
    SELECT Sub_Category, Discount, AVG(Profit / Sales) AS avg_margin
    FROM superstore_sales
    WHERE Profit IS NOT NULL AND Sales > 0
    GROUP BY Sub_Category, Discount
) t2
    ON t1.Sub_Category = t2.Sub_Category 
    AND t1.Discount = t2.Discount
SET t1.Profit = ROUND(t1.Sales * t2.avg_margin, 2)
WHERE t1.Profit IS NULL;
-- Result: 48 rows affected (0 NULL Profit rows remaining).


-- running a check
SELECT COUNT(row_id)
FROM superstore_sales
WHERE profit is null;
-- 0 rows returned 

-- converting both Profit and Sales columns to decimal
ALTER TABLE superstore_sales
MODIFY COLUMN Sales DECIMAL(10, 2),
MODIFY COLUMN Profit DECIMAL(10, 2);

-- IMPUTING MISSING POSTAL CODE VALUES
-- by Self-joining the table and backfilling City and State 

SELECT count(row_id)
FROM superstore_sales
WHERE Postal_Code = ''
OR Postal_Code IS NULL;
-- theres 150 blank/null rows

-- Preview
SELECT DISTINCT
	t2.city, 
    t2.state, 
    t1.postal_code, 
    t2.Postal_Code as fixed
FROM superstore_sales t1
JOIN superstore_sales t2
	ON t1.city = t2.city and t1.State = t2.State
WHERE (t1.Postal_Code is NULL OR TRIM(t1.postal_code)  = '')
and t2.Postal_Code <> '' ;


-- Updating the 150 blank Postal Codes using matching City + State rows
UPDATE superstore_sales t1
JOIN superstore_sales t2
    ON t1.City = t2.City 
    AND t1.State = t2.State
SET t1.Postal_Code = t2.Postal_Code
WHERE (t1.Postal_Code IS NULL OR TRIM(t1.Postal_Code) = '')
  AND t2.Postal_Code <> '' 
  AND TRIM(t2.Postal_Code) <> '';
  -- 31 rows fixed with 119 rows left 
  
  
  -- Quick check
  SELECT distinct 
	city, 
    State 
FROM superstore_sales
WHERE Postal_Code = ''
OR Postal_Code IS NULL;
-- all 119 remaining blanks are Burlington, Vermont

-- Filling Burlington, Vermont manually using research 
UPDATE superstore_sales
SET Postal_Code = '05401'
WHERE City = 'Burlington' 
  AND State = 'Vermont' 
  AND (Postal_Code IS NULL OR TRIM(Postal_Code) = '');
-- all 119 rows have been updated

  -- checking
SELECT COUNT(*) AS remaining_blanks
FROM superstore_sales
WHERE TRIM(Postal_Code) = ''
OR Postal_Code IS NULL;
-- 0 blank rows left

-- Standardizing the City column

SELECT DISTINCT city
FROM superstore_sales
ORDER BY city;
-- 'New York' and 'New York City' shoud be the same

-- Updating city
UPDATE superstore_sales
set city = 'New York City'
WHERE city = 'New York';
-- all 5 'New York' rows have been updated


-- checking
SELECT City, State, Postal_Code, COUNT(*) 
FROM superstore_sales
WHERE State = 'New York'
GROUP BY City, State, Postal_Code;

-- Standardizing the State column
SELECT DISTINCT State
FROM superstore_sales
ORDER BY State;
-- 'California' and 'Californa' shoud be same

select count(*)
from superstore_sales
WHERE state = 'Californa';
-- 5 misspelled 'California' rows

-- Updating state
UPDATE superstore_sales
set State = 'California'
WHERE State = 'Californa';
-- all 5 rows have been spelt correctly


-- checking
SELECT City, State, Postal_Code, COUNT(*) 
FROM superstore_sales
WHERE State like 'Califor%'
GROUP BY City, State, Postal_Code;

-- Standardizing Customer_Name, Ship_Mode, and Segment casing & spacing
SELECT 
	Customer_Name,
    Ship_Mode,
    Segment
FROM superstore_sales;
-- floating spaces before entries, and inconsistent capialization across all 3 columns

SELECT 
	Customer_Name,
    TRIM(Customer_Name) c_Customer_Name,
    Ship_Mode,
    CONCAT(UPPER(LEFT(TRIM(Ship_Mode), 1)), LOWER(SUBSTRING(TRIM(Ship_Mode), 2))) c_Ship_Mode, 
    Segment,
    CONCAT(UPPER(LEFT(TRIM(Segment), 1)), LOWER(SUBSTRING(TRIM(Segment), 2))) c_segment
    FROM superstore_sales;
    
    -- updating all 3 columns 
    UPDATE Superstore_sales
    set 
		Customer_Name = TRIM(Customer_Name),
        Ship_Mode = CONCAT(UPPER(LEFT(TRIM(Ship_Mode), 1)), LOWER(SUBSTRING(TRIM(Ship_Mode), 2))),
        Segment = CONCAT(UPPER(LEFT(TRIM(Segment), 1)), LOWER(SUBSTRING(TRIM(Segment), 2)));

-- checking 
SELECT 
	Customer_Name,
    Ship_Mode,
    Segment
FROM superstore_sales;
-- inconsistent capitalization left in the Customer_name column to be fixed in Power Query

-- Checking and fixing negative Quantity entries
SELECT COUNT(*) AS negative_qty_count
FROM superstore_sales
WHERE Quantity like '-%' ;
-- there are 28 negative rows

SELECT 
	Quantity, 
	replace(trim(quantity), '-', '') c_quantity
FROM superstore_sales
;

-- updating
UPDATE superstore_sales
SET Quantity = replace(trim(quantity), '-', '')
;

-- checking 
SELECT COUNT(*) AS negative_qty_count
FROM superstore_sales
WHERE Quantity like '-%' 
;
-- 0 negative rows left

-- Previewing table
SELECT * 
FROM superstore_sales;
-- looking good


-- =====================================================================
-- Part 2: Superstore Sales Exploratory Data Analysis (EDA)
-- =====================================================================

-- Question 1: What are the overall headline sales, profit, profit margin, and average shipping days?

SELECT 
    COUNT(DISTINCT Order_ID) AS total_orders,
    SUM(Quantity) AS total_units_sold,
    ROUND(SUM(Sales), 2) AS total_revenue,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND((SUM(Profit) / SUM(Sales)) * 100, 2) AS profit_margin_pct,
    ROUND(AVG(DATEDIFF(Ship_Date, Order_Date)), 0) AS avg_shipping_days
FROM superstore_sales;
-- Insight: out of 1500 total orders, a total of 8111 units were sold, generating a total revenue of '$2,070,248.15'
-- with a profit margin of 11.53%, and averaging 3 shipping days across all orders


-- Question 2: Which US regions and product categories generate the highest revenue and profit margins?


-- for region
SELECT 
    Region,
    COUNT(DISTINCT Order_ID) AS orders,
    ROUND(SUM(Sales), 2) AS total_revenue,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND((SUM(Profit) / SUM(Sales)) * 100, 2) AS profit_margin_pct
FROM superstore_sales
GROUP BY Region
ORDER BY profit_margin_pct DESC;
-- Insight: The Central and East regions generated the highest profit margins at 12.83% and 11.84% respectively, 
-- while the Central and South regions generated the highest revenue at $567,962.05 and $558,329.15 respectively.

 
 -- for product categories
 SELECT 
    Category,
    COUNT(DISTINCT Order_ID) AS orders,
    ROUND(SUM(Sales), 2) AS total_revenue,
    ROUND(SUM(Profit), 2) AS total_profit,
    ROUND((SUM(Profit) / SUM(Sales)) * 100, 2) AS profit_margin_pct
FROM superstore_sales
GROUP BY Category
ORDER BY profit_margin_pct DESC;
-- Insight: Technology and Furniture generated both the highest revenue ($1,223,491.40 and $741,382.00) 
-- and the highest profit margins (11.74% and 11.29%).


-- Question 3: At what discount percentage do retail orders stop generating profit and start losing money?

-- total profit by percentage
SELECT Discount , 
	ROUND(discount * 100, 0)  as discount_pct,
	count(*) as total_orders, 
    ROUND(sum(sales), 2) as total_revenue,
    ROUND(sum(profit), 2) as total_profit,
	ROUND((SUM(Profit) / SUM(Sales)) * 100, 2) AS profit_margin_pct
FROM superstore_sales
GROUP BY Discount
ORDER BY Discount
;
-- The highest profits are generated at 0 discount
-- And Orders stay profitable through 30% discount and turn negative at 40%+

-- grouping discounts 
SELECT 
	CASE
    WHEN Discount = 0 THEN '0% (No Discount)'
    WHEN Discount <= 0.20 THEN '1-20% (Low Discount)' 
    WHEN Discount <= 0.30 THEN '21-30% (Medium Discount)'
    ELSE 'Above 30% (High Discount)' 
    END as Discount_tier,
	count(*) as total_orders, 
    ROUND(sum(sales), 2) as total_revenue,
    ROUND(sum(profit), 2) as total_profit,
	ROUND((SUM(Profit) / SUM(Sales)) * 100, 2) AS profit_margin_pct
FROM superstore_sales
GROUP BY Discount_tier
ORDER BY Discount_tier
;
-- retail orders stop generating profit and start losing money at high discount rate (above 30%)
 
 
-- Question 4: Which specific product sub-categories are our biggest profit drivers, and which ones are bleeding money?
SELECT  
	sub_category,
	count(*) as total_orders, 
    ROUND(sum(sales), 2) as total_revenue,
    ROUND(sum(profit), 2) as total_profit,
	ROUND((SUM(Profit) / SUM(Sales)) * 100, 2) AS profit_margin_pct,
    ROUND(AVG(Discount * 100), 2) as Avg_Discount,
    RANK() OVER(ORDER BY sum(profit) desc) AS Profit_Rank
FROM superstore_sales
GROUP BY Sub_Category
ORDER BY total_profit DESC
;
-- Insight: Phones, Machines, and Tables are the highest profit drivers with '$71,832.02', '$63,199.47' and '$39,340.42' respectively
-- while Papers, Storage, and Binders generated the least profits with '$1,699.80', '$3,487.10' and '$6,145.72' respectively
 


-- Question 5: How have annual revenue and net profit trended year-over-year (2023–2025)?

-- creating a temp table, and using LAG to get yearly profit and revenue difference
WITH yearly_summary AS (
    SELECT 
        YEAR(Order_Date) AS order_year,
        COUNT(DISTINCT Order_ID) AS total_orders,
        ROUND(SUM(Sales), 2) AS total_revenue,
        ROUND(SUM(Profit), 2) AS total_profit
    FROM superstore_sales
    GROUP BY YEAR(Order_Date)
)
SELECT 
    order_year,
    total_orders,
    total_revenue,
    LAG(total_revenue) OVER(ORDER BY order_year) AS prev_year_revenue,
    ROUND(
        ((total_revenue - LAG(total_revenue) OVER(ORDER BY order_year)) / 
          LAG(total_revenue) OVER(ORDER BY order_year)) * 100, 
        2
    ) AS yoy_revenue_growth_pct,
    total_profit,
    ROUND(
        ((total_profit - LAG(total_profit) OVER(ORDER BY order_year)) / 
          LAG(total_profit) OVER(ORDER BY order_year)) * 100, 
        2
    ) AS yoy_profit_growth_pct
FROM yearly_summary
ORDER BY order_year;
-- Insight: Year-over-year revenue recovered from a -6.69% dip in 2024 to +3.17% growth in 2025, 
-- whereas net profit declined from '-2.15%' in 2024 to '-3.27%' in 2025.



CREATE DATABASE CustomerShoppingDB;
USE CustomerShoppingDB;

CREATE TABLE CustomerShopping (
    CustomerID INT PRIMARY KEY,
    Age INT,
    Gender VARCHAR(20),
    ItemPurchased VARCHAR(100),
    Category VARCHAR(50),
    PurchaseAmountUSD INT,
    Location VARCHAR(100),
    Size VARCHAR(10),
    Color VARCHAR(50),
    Season VARCHAR(20),
    ReviewRating DECIMAL(3,1),
    SubscriptionStatus VARCHAR(10),
    ShippingType VARCHAR(50),
    DiscountApplied VARCHAR(10),
    PromoCodeUsed VARCHAR(10),
    PreviousPurchases INT,
    PaymentMethod VARCHAR(50),
    FrequencyOfPurchases VARCHAR(50)
);

ALTER TABLE CustomerShopping
ADD PurchaseDate DATE;

UPDATE CustomerShopping
SET PurchaseDate =
DATE_ADD(
    '2023-01-01',
    INTERVAL (CustomerID % 730) DAY
);

CREATE VIEW vw_CustomerPurchases
AS
SELECT
    CustomerID,
    Gender,
    Category,
    PurchaseAmountUSD,
    PaymentMethod
FROM CustomerShopping;
SELECT * FROM vw_CustomerPurchases;

SELECT *
FROM CustomerShopping
WHERE ReviewRating IS NULL;

SELECT DISTINCT Category
FROM CustomerShopping;

SELECT DISTINCT PaymentMethod
FROM CustomerShopping;

SELECT Gender,
       COUNT(*) AS TotalCustomers
FROM CustomerShopping
GROUP BY Gender;

SELECT AVG(PurchaseAmountUSD) AS AvgPurchaseAmount
FROM CustomerShopping;

-- Total Revenue by Gender
SELECT
    Gender,
    SUM(PurchaseAmountUSD) AS TotalRevenue
FROM CustomerShopping
GROUP BY Gender
ORDER BY TotalRevenue DESC;

-- Customers who used a discount but spent more than the average purchase amount
SELECT
    CustomerID,
    Gender,
    ItemPurchased,
    PurchaseAmountUSD
FROM CustomerShopping
WHERE DiscountApplied = 'Yes'
AND PurchaseAmountUSD >
(
    SELECT AVG(PurchaseAmountUSD)
    FROM CustomerShopping
);

-- Top 5 Products with Highest Average Review Rating
SELECT
    ItemPurchased,
    ROUND(AVG(ReviewRating),2) AS AvgRating
FROM CustomerShopping
GROUP BY ItemPurchased
ORDER BY AvgRating DESC
LIMIT 5;

-- Compare Average Purchase Amount between Standard and Express Shipping
SELECT
    ShippingType,
    ROUND(AVG(PurchaseAmountUSD),2) AS AvgPurchaseAmount
FROM CustomerShopping
WHERE ShippingType IN ('Standard','Express')
GROUP BY ShippingType;

-- Top 5 Products with Highest % of Discounted Purchases
SELECT
    ItemPurchased,
    ROUND(
        SUM(CASE WHEN DiscountApplied='Yes' THEN 1 ELSE 0 END)
        *100.0/COUNT(*),2) AS DiscountPercentage
FROM CustomerShopping
GROUP BY ItemPurchased
ORDER BY DiscountPercentage DESC
LIMIT 5;

-- Compare Average Spend and Total Revenue Between Subscribers and Non-Subscribers
SELECT
    SubscriptionStatus,
    ROUND(AVG(PurchaseAmountUSD),2) AS AverageSpend,
    SUM(PurchaseAmountUSD) AS TotalRevenue
FROM CustomerShopping
GROUP BY SubscriptionStatus;

-- Customer Segmentation
SELECT
    CASE
        WHEN PreviousPurchases <= 2 THEN 'New'
        WHEN PreviousPurchases <= 5 THEN 'Returning'
        ELSE 'Loyal'
    END AS CustomerSegment,
    COUNT(*) AS CustomerCount
FROM CustomerShopping
GROUP BY CustomerSegment;

-- Top 3 Most Purchased Products Within Each Category
WITH ProductRank AS
(
    SELECT
        Category,
        ItemPurchased,
        COUNT(*) AS PurchaseCount,
        ROW_NUMBER() OVER
        (
            PARTITION BY Category
            ORDER BY COUNT(*) DESC
        ) AS RankNo
    FROM CustomerShopping
    GROUP BY Category, ItemPurchased
)
SELECT *
FROM ProductRank
WHERE RankNo <= 3;

-- Repeat Buyers (>5 Previous Purchases) Who Are Also Subscribers
SELECT
    CustomerID,
    PreviousPurchases,
    SubscriptionStatus
FROM CustomerShopping
WHERE PreviousPurchases > 5
AND SubscriptionStatus = 'Yes';

-- Subscription likely
SELECT
    ROUND(
        SUM(
            CASE
                WHEN SubscriptionStatus='Yes'
                THEN 1
                ELSE 0
            END
        ) * 100.0 / COUNT(*)
    ,2) AS SubscriptionRate
FROM CustomerShopping
WHERE PreviousPurchases > 5;

-- Revenue Contribution by Age Group
SELECT
    CASE
        WHEN Age BETWEEN 18 AND 25 THEN '18-25'
        WHEN Age BETWEEN 26 AND 35 THEN '26-35'
        WHEN Age BETWEEN 36 AND 45 THEN '36-45'
        WHEN Age BETWEEN 46 AND 55 THEN '46-55'
        ELSE '56+'
    END AS AgeGroup,
    SUM(PurchaseAmountUSD) AS Revenue,
    ROUND(
        SUM(PurchaseAmountUSD)*100.0/
        (SELECT SUM(PurchaseAmountUSD)
         FROM CustomerShopping),2) AS RevenueContributionPercent
FROM CustomerShopping
GROUP BY AgeGroup
ORDER BY Revenue DESC;

-- 1. Which products are gaining or losing popularity month-over-month?
WITH MonthlySales AS (
    SELECT
        ItemPurchased,
        DATE_FORMAT(PurchaseDate,'%Y-%m') AS SalesMonth,
        COUNT(*) AS SalesCount
    FROM CustomerShopping
    GROUP BY ItemPurchased,
             DATE_FORMAT(PurchaseDate,'%Y-%m')
),

ProductTrend AS (
    SELECT
        ItemPurchased,
        SalesMonth,
        SalesCount,
        LAG(SalesCount) OVER (
            PARTITION BY ItemPurchased
            ORDER BY SalesMonth
        ) AS PreviousMonthSales
    FROM MonthlySales
)

SELECT
    ItemPurchased,
    SalesMonth,
    SalesCount,
    PreviousMonthSales,
    SalesCount - PreviousMonthSales AS PopularityChange
FROM ProductTrend
WHERE PreviousMonthSales IS NOT NULL
ORDER BY PopularityChange DESC;

-- 2. Which customer segment contributes the highest profit percentage?
WITH SegmentRevenue AS (
    SELECT
        CASE
            WHEN PreviousPurchases <= 2 THEN 'New'
            WHEN PreviousPurchases <= 5 THEN 'Returning'
            ELSE 'Loyal'
        END AS CustomerSegment,
        SUM(PurchaseAmountUSD) AS Revenue
    FROM CustomerShopping
    GROUP BY CustomerSegment
)

SELECT
    CustomerSegment,
    Revenue,
    ROUND(
        Revenue * 100.0 /
        SUM(Revenue) OVER (),
        2
    ) AS RevenuePercentage
FROM SegmentRevenue
ORDER BY RevenuePercentage DESC;

-- 3. What percentage of revenue comes from the top 10% of customers?
WITH CustomerRevenue AS (
    SELECT
        CustomerID,
        SUM(PurchaseAmountUSD) AS Revenue
    FROM CustomerShopping
    GROUP BY CustomerID
),

RankedCustomers AS (
    SELECT
        CustomerID,
        Revenue,
        NTILE(10) OVER (ORDER BY Revenue DESC) AS RevenueDecile
    FROM CustomerRevenue
)

SELECT
    ROUND(
        SUM(
            CASE
                WHEN RevenueDecile = 1
                THEN Revenue
                ELSE 0
            END
        ) * 100.0 /
        SUM(Revenue),
        2
    ) AS Top10PercentRevenueContribution
FROM RankedCustomers;

-- 4. Which regions are outperforming the company average growth rate?
WITH RegionRevenue AS (
    SELECT
        Location,
        DATE_FORMAT(PurchaseDate,'%Y-%m') AS SalesMonth,
        SUM(PurchaseAmountUSD) AS Revenue
    FROM CustomerShopping
    GROUP BY Location,
             DATE_FORMAT(PurchaseDate,'%Y-%m')
),

RegionGrowth AS (
    SELECT
        Location,
        SalesMonth,
        Revenue,
        LAG(Revenue) OVER (
            PARTITION BY Location
            ORDER BY SalesMonth
        ) AS PrevRevenue
    FROM RegionRevenue
)

SELECT
    Location,
    ROUND(
        AVG(
            ((Revenue - PrevRevenue) / PrevRevenue) * 100
        ),
        2
    ) AS AvgGrowthRate
FROM RegionGrowth
WHERE PrevRevenue IS NOT NULL
GROUP BY Location
ORDER BY AvgGrowthRate DESC;

-- 5. Which products have high ratings but low sales (opportunity analysis)?
WITH ProductPerformance AS (
    SELECT
        ItemPurchased,
        AVG(ReviewRating) AS AvgRating,
        COUNT(*) AS SalesCount
    FROM CustomerShopping
    GROUP BY ItemPurchased
)

SELECT
    ItemPurchased,
    ROUND(AvgRating,2) AS AvgRating,
    SalesCount
FROM ProductPerformance
WHERE AvgRating >
(
    SELECT AVG(ReviewRating)
    FROM CustomerShopping
)
AND SalesCount <
(
    SELECT AVG(ProductSales)
    FROM (
        SELECT COUNT(*) AS ProductSales
        FROM CustomerShopping
        GROUP BY ItemPurchased
    ) x
)
ORDER BY AvgRating DESC;

-- 6. Which products generate repeat purchases most frequently?
SELECT
    ItemPurchased,
    COUNT(*) AS RepeatPurchaseCount
FROM CustomerShopping
WHERE PreviousPurchases > 5
GROUP BY ItemPurchased
ORDER BY RepeatPurchaseCount DESC;

-- 7. Which customer age group has the highest lifetime value?
SELECT
    CASE
        WHEN Age BETWEEN 18 AND 25 THEN '18-25'
        WHEN Age BETWEEN 26 AND 35 THEN '26-35'
        WHEN Age BETWEEN 36 AND 45 THEN '36-45'
        WHEN Age BETWEEN 46 AND 55 THEN '46-55'
        ELSE '56+'
    END AS AgeGroup,

    ROUND(
        AVG(
            PurchaseAmountUSD *
            (PreviousPurchases + 1)
        ),
        2
    ) AS EstimatedLTV

FROM CustomerShopping
GROUP BY AgeGroup
ORDER BY EstimatedLTV DESC;

-- 8. What is the churn rate among subscribers vs non-subscribers?
SELECT
    SubscriptionStatus,

    COUNT(*) AS TotalCustomers,

    SUM(
        CASE
            WHEN PreviousPurchases <= 1
            THEN 1
            ELSE 0
        END
    ) AS ChurnedCustomers,

    ROUND(
        SUM(
            CASE
                WHEN PreviousPurchases <= 1
                THEN 1
                ELSE 0
            END
        ) * 100.0 /
        COUNT(*),
        2
    ) AS ChurnRate
FROM CustomerShopping
GROUP BY SubscriptionStatus;

-- 9. Which seasons generate the highest revenue growth?
WITH SeasonalRevenue AS (
    SELECT
        Season,
        YEAR(PurchaseDate) AS SalesYear,
        SUM(PurchaseAmountUSD) AS Revenue
    FROM CustomerShopping
    GROUP BY Season,
             YEAR(PurchaseDate)
),

SeasonGrowth AS (
    SELECT
        Season,
        SalesYear,
        Revenue,
        LAG(Revenue) OVER (
            PARTITION BY Season
            ORDER BY SalesYear
        ) AS PrevRevenue
    FROM SeasonalRevenue
)

SELECT
    Season,
    SalesYear,
    Revenue,

    ROUND(
        ((Revenue - PrevRevenue) / PrevRevenue) * 100,
        2
    ) AS GrowthPercent

FROM SeasonGrowth
WHERE PrevRevenue IS NOT NULL
ORDER BY GrowthPercent DESC;

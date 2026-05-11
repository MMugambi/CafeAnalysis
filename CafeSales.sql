CREATE DATABASE [CafeSales]

USE [CafeSales]


-- Creating a staging table for loading the data
CREATE TABLE Transactions_staging(
    TransactionID NVARCHAR(50),
    Item NVARCHAR(255),
    Quantity NVARCHAR(20),
    PricePerUnit NVARCHAR(30),
    TotalSpent NVARCHAR(30),
    PaymentMethod NVARCHAR(50),
    StoreLocation NVARCHAR(50),
    TransactionDate NVARCHAR(20)

)

-- Bulk insert from CSV file to staging table
BULK INSERT Transactions_staging
FROM '/var/opt/mssql/data/dirty_cafe_sales.csv'
WITH (
    FIELDTERMINATOR = ',',
    ROWTERMINATOR = '\n',
    FIRSTROW = 2,
    TABLOCK,
    ERRORFILE = 'transactionerrors.log'
)


SELECT * FROM Transactions_staging
WHERE TotalSpent = 'ERROR'

SELECT * FROM Transactions_staging
WHERE Item = 'UNKNOWN' OR Item IS NULL

SELECT DISTINCT TransactionID, Item, Quantity, PricePerUnit, TotalSpent, PaymentMethod, StoreLocation, TransactionDate
FROM Transactions_staging

SELECT COUNT(*) AS NullTransactions,
    SUM(CASE WHEN TransactionID IS NULL OR TransactionID IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_TransactionID,
    SUM(CASE WHEN Item IS NULL OR Item IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_Item,
    SUM(CASE WHEN Quantity IS NULL OR QUANTITY IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_Quantity,
    SUM(CASE WHEN PricePerUnit IS NULL OR PricePerUnit IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_Price,
    SUM(CASE WHEN TotalSpent IS NULL OR TotalSpent IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_TotalSpent,
    SUM(CASE WHEN PaymentMethod IS NULL OR PaymentMethod IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_PaymentMethod,
    SUM(CASE WHEN StoreLocation IS NULL OR StoreLocation IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_StoreLocation,
    SUM(CASE WHEN TransactionDate IS NULL OR TransactionDate IN ('ERROR', 'UNKNOWN') THEN 1 ELSE 0 END) AS Filtered_TransactionDate
FROM Transactions_staging

-- TransactionID has no errors, null or unknown values sama as TransactionDate
-- For categorical values we will replace all the values to NULL for our reporting
UPDATE Transactions_staging
SET
    Item = CASE WHEN Item IN ('ERROR', 'UNKNOWN') THEN NULL ELSE Item END,
    StoreLocation = CASE WHEN StoreLocation IN ('ERROR', 'UNKNOWN') THEN NULL ELSE StoreLocation END,
    PaymentMethod = CASE WHEN PaymentMethod IN('ERROR', 'UNKNOWN') THEN NULL ELSE PaymentMethod END
WHERE
    Item IN ('ERROR', 'UNKNOWN') OR StoreLocation IN ('ERROR', 'UNKNOWN') OR PaymentMethod IN ('ERROR', 'UNKNOWN')

SELECT * FROM Transactions_staging

SELECT DISTINCT PricePerUnit FROM Transactions_staging
SELECT DISTINCT TotalSpent FROM Transactions_staging
SELECT DISTINCT Quantity FROM Transactions_staging

-- The Numeric values have some errors and unknown values, we can try to derive the alues from other columns
-- Having a count of how many bad values we have for each numeric column
SELECT 
        CASE WHEN Quantity NOT IN ('ERROR', 'UNKNOWN') AND Quantity IS NOT NULL THEN 'Valid' ELSE 'Bad' END AS Qty_Status,
        CASE WHEN PricePerUnit NOT IN ('ERROR', 'UNKNOWN') AND PricePerUnit IS NOT NULL THEN 'Valid' ELSE 'Bad' END AS Price_status,
        CASE WHEN TotalSpent NOT IN ('ERROR', 'UNKNOWN') AND TotalSpent IS NOT NULL THEN 'Valid' ELSE 'Bad' END AS TotalSpent_status,
        COUNT(*) AS Row_Count
        FROM Transactions_staging
        GROUP BY
        CASE WHEN Quantity NOT IN ('ERROR', 'UNKNOWN') AND Quantity IS NOT NULL THEN 'Valid' ELSE 'Bad' END,
        CASE WHEN PricePerUnit NOT IN ('ERROR','UNKNOWN') AND PricePerUnit IS NOT NULL THEN 'Valid' ELSE 'Bad' END,
        CASE WHEN TotalSpent   NOT IN ('ERROR','UNKNOWN') AND TotalSpent IS NOT NULL   THEN 'Valid' ELSE 'Bad' END;



UPDATE Transactions_staging
SET TotalSpent = CAST(CAST( Quantity AS DECIMAL(10, 1)) * CAST(PricePerUnit AS DECIMAL (10, 2)) AS NVARCHAR(20))
WHERE (TotalSpent IS NULL OR TotalSpent IN ('ERROR', 'UNKNOWN'))
AND Quantity NOT IN ('ERROR', 'UNKNOWN') AND Quantity IS NOT NULL
AND PricePerUnit NOT IN ('ERROR','UNKNOWN') AND PricePerUnit IS NOT NULL

UPDATE Transactions_staging
SET Quantity = CAST(CAST( TotalSpent AS DECIMAL (10, 1)) / NULLIF(CAST(PricePerUnit AS DECIMAL(10, 2)), 0) AS NVARCHAR (20))
WHERE ( Quantity IS NULL OR Quantity IN ('ERROR', 'UNKNOWN'))
AND TotalSpent NOT IN ('ERROR', 'UNKNOWN') AND TotalSpent IS NOT NULL
AND PricePerUnit NOT IN ('ERROR', 'UNKNOWN') AND PricePerUnit IS NOT NULL

UPDATE Transactions_staging
SET PricePerUnit = CAST(CAST(TotalSpent AS DECIMAL(10,1)) / NULLIF(CAST(Quantity AS DECIMAL(10,2)), 0) AS NVARCHAR (20))
WHERE (PricePerUnit IS NULL OR PricePerUnit In ('ERROR', 'UNKNOWN'))
AND TotalSpent NOT IN ('ERROR', 'UNKNOWN') AND TotalSpent IS NOT NULL
AND Quantity NOT IN ('ERROR', 'UNKNOWN') AND Quantity IS NOT NULL

-- Archiving the data that wa not recovered to a separate table
SELECT * INTO Transcations_unrecovered
FROM Transactions_staging
WHERE TotalSpent IN ('ERROR','UNKNOWN') OR TotalSpent IS NULL
OR Quantity IN ('ERROR','UNKNOWN') OR Quantity IS NULL
OR PricePerUnit IN ('ERROR','UNKNOWN') OR PricePerUnit IS NULL

SELECT COUNT(*)AS UnrecoveredTransactiona FROM Transcations_unrecovered

-- Deleting the unrecovered transactions from the staging table
DELETE FROM Transactions_staging
WHERE TotalSpent IN ('ERROR','UNKNOWN') OR TotalSpent IS NULL
OR Quantity IN ('ERROR','UNKNOWN') OR Quantity IS NULL
OR PricePerUnit IN ('ERROR','UNKNOWN') OR PricePerUnit IS NULL


SELECT
    SUM(CASE WHEN TotalSpent IN ('ERROR','UNKNOWN') OR TotalSpent IS NULL   THEN 1 ELSE 0 END) AS Still_Bad_TotalSpent,
    SUM(CASE WHEN Quantity IN ('ERROR','UNKNOWN') OR Quantity IS NULL     THEN 1 ELSE 0 END) AS Still_Bad_Quantity,
    SUM(CASE WHEN PricePerUnit IN ('ERROR','UNKNOWN') OR PricePerUnit IS NULL THEN 1 ELSE 0 END) AS Still_Bad_PricePerUnit
FROM Transactions_Staging

SELECT * FROM Transactions_staging


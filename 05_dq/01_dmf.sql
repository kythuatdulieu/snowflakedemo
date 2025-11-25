USE DATABASE TRADING_ANALYTICS;
USE SCHEMA DQ;

-- 1. Metric to count NULL values in a specific column
-- Đếm số lượng giá trị NULL trong một cột cụ thể
CREATE OR REPLACE DATA METRIC FUNCTION COUNT_NULLS(
  T TABLE(C1 STRING)
)
RETURNS NUMBER
AS
$$
  SELECT COUNT(*) 
  FROM T 
  WHERE C1 IS NULL
$$;

-- 2. Metric to count negative values in a numeric column
-- Đếm số lượng giá trị âm trong một cột số
CREATE OR REPLACE DATA METRIC FUNCTION COUNT_NEGATIVE_VALUES(
  T TABLE(C1 NUMBER)
)
RETURNS NUMBER
AS
$$
  SELECT COUNT(*) 
  FROM T 
  WHERE C1 < 0
$$;

-- 3. Metric to check for duplicates based on a single column
-- Đếm số lượng bản ghi trùng lặp dựa trên một cột
CREATE OR REPLACE DATA METRIC FUNCTION COUNT_DUPLICATES(
  T TABLE(C1 STRING)
)
RETURNS NUMBER
AS
$$
  SELECT COUNT(C1) - COUNT(DISTINCT C1)
  FROM T
$$;

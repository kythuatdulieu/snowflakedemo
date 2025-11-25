/*
********************************************************************************************
* Get started with data quality monitoring for TRADING_ANALYTICS
* This script sets up DMFs, Schedules, and Expectations for Silver tables.
********************************************************************************************
* Access control setup
********************************************************************************************
*/

-- Ask your account admin to grant the following privileges to set up and review data metric functions (DMF).
-- USE ROLE ACCOUNTADMIN;
-- GRANT EXECUTE DATA METRIC FUNCTION ON ACCOUNT TO ROLE SYSADMIN;
-- GRANT DATABASE ROLE SNOWFLAKE.DATA_METRIC_USER TO ROLE SYSADMIN;

-- GRANT USAGE ON DATABASE TRADING_ANALYTICS TO ROLE SYSADMIN;
-- GRANT USAGE ON SCHEMA TRADING_ANALYTICS.DQ TO ROLE SYSADMIN;
-- GRANT CREATE DATA METRIC FUNCTION ON SCHEMA TRADING_ANALYTICS.DQ TO ROLE SYSADMIN;

USE DATABASE TRADING_ANALYTICS;
USE SCHEMA SILVER;

/*
******************************************************************************
* Define schedule and add DMF association and expectation to object
******************************************************************************
*/

-- Define schedule on target objects (tables) to run DMFs.
-- Setting schedule to 60 minutes for Silver tables.

ALTER TABLE H_FX_RATES SET DATA_METRIC_SCHEDULE = '60 MINUTE';
ALTER TABLE H_COMMODITIES SET DATA_METRIC_SCHEDULE = '60 MINUTE';
ALTER TABLE H_ECON_EVENTS SET DATA_METRIC_SCHEDULE = '60 MINUTE';

-- Associate DMFs for row count, freshness, null count and add an expectation.
-- Using System DMFs (SNOWFLAKE.CORE.*) and Custom DMFs (TRADING_ANALYTICS.DQ.*)

-- 1. H_FX_RATES Configuration
ALTER TABLE H_FX_RATES
  ADD DATA METRIC FUNCTION
  SNOWFLAKE.CORE.ROW_COUNT ON (),                                       -- System: Volume
  SNOWFLAKE.CORE.FRESHNESS ON (LOAD_TS),                                -- System: Freshness
  SNOWFLAKE.CORE.NULL_COUNT ON (PRICE),                                 -- System: Null checks
  TRADING_ANALYTICS.DQ.COUNT_NEGATIVE_VALUES ON (PRICE);                -- Custom: Business Logic

-- 2. H_COMMODITIES Configuration
ALTER TABLE H_COMMODITIES
  ADD DATA METRIC FUNCTION
  SNOWFLAKE.CORE.NULL_COUNT ON (SYMBOL),
  TRADING_ANALYTICS.DQ.COUNT_NEGATIVE_VALUES ON (VOLUME);

/*
******************************************************************************
* Create a Custom DMF (Referential Integrity Example)
******************************************************************************
*/

USE SCHEMA DQ;

-- Create a DMF to validate referential integrity.
-- Example: Check if SYMBOL in the target table exists in a reference table (e.g., MASTER_SYMBOLS).
-- This user-defined DMF returns the number of records where the value of a column in a table does not have a corresponding value in the column of another table:

CREATE OR REPLACE DATA METRIC FUNCTION
  REFERENTIAL_CHECK_SYMBOL(ARG_T1 TABLE(ARG_C1 STRING), ARG_T2 TABLE(ARG_C2 STRING))
  RETURNS NUMBER AS
  $$
    SELECT COUNT(*) FROM ARG_T1
    WHERE ARG_C1 NOT IN (SELECT ARG_C2 FROM ARG_T2)
  $$;

-- Apply the referential check (Example usage - requires MASTER_SYMBOLS table)
-- ALTER TABLE TRADING_ANALYTICS.SILVER.H_FX_RATES
--   ADD DATA METRIC FUNCTION TRADING_ANALYTICS.DQ.REFERENTIAL_CHECK_SYMBOL
--     ON (SYMBOL, TABLE(TRADING_ANALYTICS.SILVER.MASTER_SYMBOLS(SYMBOL)));

/*
******************************************************************************
* Review Results
******************************************************************************
* Navigate to the table data quality page to review DMF results or query:
*/
-- SELECT * FROM SNOWFLAKE.LOCAL.DATA_QUALITY_MONITORING_RESULTS
-- WHERE TABLE_DATABASE = 'TRADING_ANALYTICS'
--   AND TABLE_SCHEMA = 'SILVER';

USE DATABASE TRADING_ANALYTICS;
USE SCHEMA SILVER;

SELECT * FROM VW_FX_NORMALIZED;

CREATE OR REPLACE VIEW SILVER.VW_FX_NORMALIZED AS
SELECT
  r.SOURCE_ID,
  r.FILE_NAME,
  r.SNAPSHOT_TS,
  r.BATCH_ID,
  item.value:symbol::STRING AS SYMBOL,
  item.value:name::STRING AS NAME,
  item.value:price::FLOAT AS PRICE,
  item.value:change::FLOAT AS CHANGE,
  item.value:change_percent::FLOAT AS CHANGE_PERCENT,
  MD5(TO_JSON(OBJECT_CONSTRUCT('symbol', item.value:symbol, 'price', item.value:price, 'change', item.value:change, 'change_percent', item.value:change_percent))) AS ROW_HASH
FROM BRONZE.RAW_YFH_FX r,
LATERAL FLATTEN(input => r.DATA:items) item;

CREATE OR REPLACE VIEW SILVER.VW_COMMODITIES_NORMALIZED AS
SELECT
  r.SOURCE_ID,
  r.FILE_NAME,
  r.SNAPSHOT_TS,
  r.BATCH_ID,
  item.value:symbol::STRING AS SYMBOL,
  item.value:name::STRING AS NAME,
  item.value:price::FLOAT AS PRICE,
  item.value:change::FLOAT AS CHANGE,
  item.value:change_percent::FLOAT AS CHANGE_PERCENT,
  item.value:volume::FLOAT AS VOLUME,
  item.value:open_interest::FLOAT AS OPEN_INTEREST,
  MD5(TO_JSON(item.value)) AS ROW_HASH
FROM BRONZE.RAW_YFH_COMMODITIES r,
LATERAL FLATTEN(input => r.DATA:items) item;

CREATE OR REPLACE VIEW SILVER.VW_INDICES_NORMALIZED AS
SELECT
  r.SOURCE_ID,
  r.FILE_NAME,
  r.SNAPSHOT_TS,
  r.BATCH_ID,
  item.value:symbol::STRING AS SYMBOL,
  item.value:name::STRING AS NAME,
  item.value:price::FLOAT AS PRICE,
  item.value:change::FLOAT AS CHANGE,
  item.value:change_percent::FLOAT AS CHANGE_PERCENT,
  MD5(TO_JSON(item.value)) AS ROW_HASH
FROM BRONZE.RAW_YFH_INDICES r,
LATERAL FLATTEN(input => r.DATA:items) item;

CREATE OR REPLACE VIEW SILVER.VW_ECON_EVENTS_NORMALIZED AS
SELECT
  r.SOURCE_ID,
  r.FILE_NAME,
  r.SNAPSHOT_TS,
  r.BATCH_ID,
  r.DATA:event_id::STRING AS EVENT_ID,
  r.DATA:name::STRING AS EVENT_NAME,
  r.DATA:country::STRING AS COUNTRY,
  r.DATA:currency::STRING AS CURRENCY,
  r.DATA:importance::STRING AS IMPORTANCE,
  r.DATA:time::STRING AS EVENT_TIME,
  r.DATA:actual::STRING AS ACTUAL,
  r.DATA:forecast::STRING AS FORECAST,
  r.DATA:previous::STRING AS PREVIOUS,
  MD5(TO_JSON(r.DATA)) AS ROW_HASH
FROM BRONZE.RAW_INV_CALENDAR r;

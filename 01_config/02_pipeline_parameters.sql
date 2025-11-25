USE DATABASE TRADING_ANALYTICS;
USE SCHEMA CONFIG;

CREATE OR REPLACE TABLE PIPELINE_PARAMETERS (
  PARAM_KEY STRING PRIMARY KEY,
  PARAM_VALUE STRING,
  DESCRIPTION STRING,
  UPDATED_AT TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP()
);

DELETE FROM PIPELINE_PARAMETERS;

INSERT INTO PIPELINE_PARAMETERS (PARAM_KEY, PARAM_VALUE, DESCRIPTION) VALUES
  ('BRONZE_BATCH_LIMIT', '5', 'Max number of files audited per orchestration tick to cap concurrency.'),
  ('SILVER_BATCH_LIMIT', '5', 'Max number of snapshots promoted to silver per task execution.'),
  ('TASK_BRONZE_FREQUENCY_CRON', 'USING CRON 0 */2 * * * UTC', 'Run audit/queue loader every 2 minutes.'),
  ('TASK_SILVER_FREQUENCY_CRON', 'USING CRON 30 */2 * * * UTC', 'Run silver promotion tasks 1 minute after audit.'),
  ('TASK_DQ_FREQUENCY_CRON', 'USING CRON 0 */5 * * * UTC', 'Execute DQ monitoring every 5 minutes.'),
  ('WAREHOUSE_NAME', 'COMPUTE_WH', 'Shared warehouse for all tasks (autosuspend).');

/* =============================================================================
   Script 08 : Daily operations, scheduling, new feeds, troubleshooting
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   ============================================================================= */

/* ---------------------------------------------------------------------------
   1. COMMON OPERATIONS
   --------------------------------------------------------------------------- */

CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();                  -- daily load, all tables
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES('ORDERS');          -- one table
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES('ORDERS', TRUE);    -- reload even if unchanged

UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET LOAD_TYPE = 'APPEND'       WHERE TABLE_NAME = 'ORDERS';   -- switch to append
UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET LOAD_TYPE = 'TRUNCATE_LOAD' WHERE TABLE_NAME = 'ORDERS';  -- back to truncate & load
UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET IS_ACTIVE = FALSE           WHERE TABLE_NAME = 'REVIEWS';  -- pause a feed
UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET ON_ERROR  = 'CONTINUE'      WHERE TABLE_NAME = 'ORDERS';   -- skip bad rows

CALL SALES_DEV.RAW.SP_VALIDATE_LOAD();                  -- validate the latest load run
CALL SALES_DEV.RAW.SP_VALIDATE_LOAD('<run_id>');        -- validate a specific load run
CALL SALES_DEV.RAW.SP_ARCHIVE_FILES();                  -- archive validated files, purge archive > 30 days
CALL SALES_DEV.RAW.SP_ARCHIVE_FILES(NULL, NULL);        -- archive, never purge

SELECT RULE_ID, TABLE_NAME, RULE_TYPE, COLUMN_NAME, RULE_VALUE, SEVERITY, IS_ACTIVE
FROM   SALES_DEV.AUDIT.VALIDATION_RULES ORDER BY TABLE_NAME, RULE_ID;                   -- list the rules
UPDATE SALES_DEV.AUDIT.VALIDATION_RULES SET IS_ACTIVE = FALSE WHERE RULE_ID = 0;       -- switch off a rule (put the RULE_ID)
UPDATE SALES_DEV.AUDIT.VALIDATION_RULES SET SEVERITY = 'WARN' WHERE RULE_ID = 0;       -- make a rule non-blocking (put the RULE_ID)

-- Housekeeping: once a day's load is confirmed, older files can be removed
-- REMOVE @SALES_DEV.RAW.STG_RAW_FILES PATTERN = '.*_20261105_.*';

/* ---------------------------------------------------------------------------
   2. SCHEDULE: daily at 6:00 AM IST (tasks are created suspended)
   --------------------------------------------------------------------------- */

CREATE OR REPLACE TASK SALES_DEV.RAW.TSK_DAILY_RAW_LOAD
    WAREHOUSE = COMPUTE_WH
    SCHEDULE  = 'USING CRON 0 6 * * * Asia/Kolkata'
    COMMENT   = 'Daily stage -> RAW load'
AS
EXECUTE IMMEDIATE $$
BEGIN
    CALL SALES_DEV.RAW.SP_ROUTE_LANDING_FILES();   -- root files -> table folders
    CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();        -- truncate & load
    CALL SALES_DEV.RAW.SP_VALIDATE_LOAD();         -- run the validation rules
    CALL SALES_DEV.RAW.SP_ARCHIVE_FILES();         -- archive validated files only
END;
$$;

ALTER TASK SALES_DEV.RAW.TSK_DAILY_RAW_LOAD RESUME;

EXECUTE TASK SALES_DEV.RAW.TSK_DAILY_RAW_LOAD;              -- run once now

SELECT NAME, STATE, SCHEDULED_TIME, COMPLETED_TIME, ERROR_MESSAGE
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.TASK_HISTORY(TASK_NAME => 'TSK_DAILY_RAW_LOAD'))
ORDER  BY SCHEDULED_TIME DESC;

-- ALTER TASK SALES_DEV.RAW.TSK_DAILY_RAW_LOAD SUSPEND;    -- stop it (saves trial credits)

/* ---------------------------------------------------------------------------
   3. ADD A NEW FEED - no code change: one table + one config row
   --------------------------------------------------------------------------- */

CREATE OR REPLACE TABLE SALES_DEV.RAW.CUSTOMERS (
    CUSTOMER_ID        NUMBER(10,0),
    CUSTOMER_NAME      VARCHAR(100),
    CITY               VARCHAR(50),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

INSERT INTO SALES_DEV.AUDIT.LOAD_CONFIG
    (TABLE_NAME, STAGE_PATH, FILE_FORMAT, TARGET_COLUMNS, SELECT_LIST, LOAD_TYPE, ON_ERROR, LOAD_ORDER)
VALUES
('CUSTOMERS', 'customers/', 'FF_CSV',
 'CUSTOMER_ID, CUSTOMER_NAME, CITY, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, $2, $3, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 130);

-- PUT 'file://C:/snowflake_files/daily/20261107/customers_20261107_060000.csv' @SALES_DEV.RAW.STG_RAW_FILES/customers/ AUTO_COMPRESS = TRUE;
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES('CUSTOMERS');

/* ---------------------------------------------------------------------------
   4. DAILY LOAD TRACKING
   --------------------------------------------------------------------------- */

-- One line per load day: how many tables loaded, skipped or failed
SELECT LOAD_DATE,
       COUNT(DISTINCT RUN_ID)                       AS RUNS,
       COUNT_IF(STATUS = 'SUCCESS')                 AS TABLES_LOADED,
       COUNT_IF(STATUS = 'NO_NEW_FILES')            AS TABLES_SKIPPED,
       COUNT_IF(STATUS IN ('FAILED', 'NO_FILE_FOUND', 'LOADED_WITH_ERRORS')) AS TABLES_WITH_ISSUES,
       SUM(ROWS_LOADED)                             AS ROWS_LOADED
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
GROUP  BY LOAD_DATE
ORDER  BY LOAD_DATE DESC;

-- Which business date each table holds today (last successful load per table)
SELECT TABLE_NAME, FILE_DATE, FILE_NAME, ROWS_LOADED, LOAD_DATE, END_TS
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
WHERE  STATUS = 'SUCCESS'
QUALIFY ROW_NUMBER() OVER (PARTITION BY TABLE_NAME ORDER BY END_TS DESC) = 1
ORDER  BY TABLE_NAME;

-- Table-by-day history (e.g. ORDERS): which file was loaded on which day
SELECT LOAD_DATE, FILE_DATE, STATUS, FILE_NAME, ROWS_LOADED, START_TS
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
WHERE  TABLE_NAME = 'ORDERS'
ORDER  BY START_TS DESC;

/* ---------------------------------------------------------------------------
   5. TROUBLESHOOTING
   --------------------------------------------------------------------------- */

-- 5a. Failed or partial loads (framework audit)
SELECT TABLE_NAME, LOAD_TYPE, STATUS, FILE_NAME, ERROR_MESSAGE, COPY_RESULT, COPY_SQL
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
WHERE  STATUS NOT IN ('SUCCESS', 'NO_NEW_FILES')
QUALIFY ROW_NUMBER() OVER (PARTITION BY TABLE_NAME ORDER BY START_TS DESC) = 1;

-- 5b. NO_FILE_FOUND or the wrong file picked: file-to-table map + latest file per table
ALTER STAGE SALES_DEV.RAW.STG_RAW_FILES REFRESH;

-- Which table each staged file belongs to (NULL = file is not inside a table folder)
SELECT d.RELATIVE_PATH AS STAGED_FILE,
       c.TABLE_NAME    AS LOADS_INTO
FROM   DIRECTORY(@SALES_DEV.RAW.STG_RAW_FILES) d
LEFT JOIN SALES_DEV.AUDIT.LOAD_CONFIG c
       ON STARTSWITH(d.RELATIVE_PATH, c.STAGE_PATH)
ORDER  BY c.TABLE_NAME NULLS FIRST, d.RELATIVE_PATH;

-- The file TRUNCATE_LOAD will use for each table (latest timestamp wins)
SELECT c.TABLE_NAME,
       COUNT(d.RELATIVE_PATH)                                                         AS FILES_IN_STAGE,
       MAX_BY(d.RELATIVE_PATH, REGEXP_SUBSTR(d.RELATIVE_PATH, '[0-9]{8}_[0-9]{6}'))   AS LATEST_FILE
FROM   SALES_DEV.AUDIT.LOAD_CONFIG c
LEFT JOIN DIRECTORY(@SALES_DEV.RAW.STG_RAW_FILES) d
       ON STARTSWITH(d.RELATIVE_PATH, c.STAGE_PATH)
GROUP  BY c.TABLE_NAME
ORDER  BY c.TABLE_NAME;

-- 5c. Snowflake's own load history, including failed loads
SELECT FILE_NAME, STATUS, ROW_COUNT, ERROR_COUNT,
       FIRST_ERROR_MESSAGE, FIRST_ERROR_LINE_NUMBER, FIRST_ERROR_COLUMN_NAME
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.COPY_HISTORY(
          TABLE_NAME => 'SALES_DEV.RAW.EMPLOYEES',
          START_TIME => DATEADD(HOUR, -24, CURRENT_TIMESTAMP())));

-- 5d. Every rejected row: load with CONTINUE, then VALIDATE
UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET ON_ERROR = 'CONTINUE' WHERE TABLE_NAME = 'EMPLOYEES';
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES('EMPLOYEES', TRUE);

SELECT ERROR, FILE, LINE, CHARACTER, COLUMN_NAME, REJECTED_RECORD
FROM   TABLE(VALIDATE(SALES_DEV.RAW.EMPLOYEES, JOB_ID => '_last'));

UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET ON_ERROR = 'ABORT_STATEMENT' WHERE TABLE_NAME = 'EMPLOYEES';

-- 5e. Validation failures and archive skips
-- Anything that did not pass, with the SQL that found it
SELECT TABLE_NAME, RULE_TYPE, COLUMN_NAME, SEVERITY, EXPECTED_VALUE, ACTUAL_VALUE, STATUS, ERROR_MESSAGE, CHECK_SQL
FROM   SALES_DEV.AUDIT.VALIDATION_RESULTS
WHERE  STATUS <> 'PASS'
  AND  VALIDATION_RUN_ID = (SELECT VALIDATION_RUN_ID FROM SALES_DEV.AUDIT.VALIDATION_RESULTS
                            ORDER BY CHECKED_AT DESC LIMIT 1)
ORDER  BY SEVERITY, TABLE_NAME;

SELECT TABLE_NAME, ACTION, FILE_NAME, REASON, ACTION_TS
FROM   SALES_DEV.AUDIT.ARCHIVE_LOG
WHERE  ACTION = 'SKIPPED'
ORDER  BY ACTION_TS DESC;

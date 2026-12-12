/* =============================================================================
   Script 06 : Day 2 - truncate & load, validate, archive the next day's files
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   Day 2 files are FULL extracts (yesterday's rows + changes), as a truncate & load
   feed delivers them. After the run each table holds exactly its Day 2 file.
   ============================================================================= */

-- 1. Upload Day 2 files in one go (Day 1 files stay in the stage)
PUT 'file://C:/snowflake_files/daily/20261106/*.csv'     @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
PUT 'file://C:/snowflake_files/daily/20261106/*.json'    @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
PUT 'file://C:/snowflake_files/daily/20261106/*.parquet' @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = FALSE OVERWRITE = TRUE;

-- 1b. Route them into their table folders
CALL SALES_DEV.RAW.SP_ROUTE_LANDING_FILES();

-- 2. Which file will each table use now? LATEST_FILE should be the 20261106 file
ALTER STAGE SALES_DEV.RAW.STG_RAW_FILES REFRESH;

-- The file TRUNCATE_LOAD will use for each table (latest timestamp wins)
SELECT c.TABLE_NAME,
       COUNT(d.RELATIVE_PATH)                                                         AS FILES_IN_STAGE,
       MAX_BY(d.RELATIVE_PATH, REGEXP_SUBSTR(d.RELATIVE_PATH, '[0-9]{8}_[0-9]{6}'))   AS LATEST_FILE
FROM   SALES_DEV.AUDIT.LOAD_CONFIG c
LEFT JOIN DIRECTORY(@SALES_DEV.RAW.STG_RAW_FILES) d
       ON STARTSWITH(d.RELATIVE_PATH, c.STAGE_PATH)
GROUP  BY c.TABLE_NAME
ORDER  BY c.TABLE_NAME;

-- 3. Load: each table is emptied and reloaded from its Day 2 file
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();

-- 4a. This run's audit rows (SUCCESS, FILE_NAME = the 20261106 file)
SELECT LOAD_DATE, FILE_DATE, TABLE_NAME, LOAD_TYPE, STATUS, FILE_NAME, ROWS_LOADED, ERRORS_SEEN, ERROR_MESSAGE
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
WHERE  RUN_ID = (SELECT RUN_ID FROM SALES_DEV.AUDIT.LOAD_AUDIT ORDER BY START_TS DESC LIMIT 1)
ORDER  BY TABLE_NAME;

-- 4b. Each table now holds rows from ONE file only: the Day 2 file
SELECT 'REGIONS'     AS TBL, SRC_FILE_NAME, COUNT(*) AS ROWS_IN_TABLE FROM SALES_DEV.RAW.REGIONS     GROUP BY 1, 2 UNION ALL
SELECT 'COUNTRIES',          SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.COUNTRIES   GROUP BY 1, 2 UNION ALL
SELECT 'LOCATIONS',          SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.LOCATIONS   GROUP BY 1, 2 UNION ALL
SELECT 'DEPARTMENTS',        SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.DEPARTMENTS GROUP BY 1, 2 UNION ALL
SELECT 'JOBS',               SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.JOBS        GROUP BY 1, 2 UNION ALL
SELECT 'JOB_HISTORY',        SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.JOB_HISTORY GROUP BY 1, 2 UNION ALL
SELECT 'EMPLOYEES',          SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.EMPLOYEES   GROUP BY 1, 2 UNION ALL
SELECT 'USERS',              SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.USERS       GROUP BY 1, 2 UNION ALL
SELECT 'PRODUCTS',           SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.PRODUCTS    GROUP BY 1, 2 UNION ALL
SELECT 'ORDERS',             SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.ORDERS      GROUP BY 1, 2 UNION ALL
SELECT 'REVIEWS',            SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.REVIEWS     GROUP BY 1, 2 UNION ALL
SELECT 'FAMILY_RAW',         SRC_FILE_NAME, COUNT(*)                  FROM SALES_DEV.RAW.FAMILY_RAW  GROUP BY 1, 2
ORDER BY 1, 2;

-- 4c. Changed record: IT_PROG is ONE row with the new salary limits (no history in RAW)
SELECT JOB_ID, JOB_TITLE, MIN_SALARY, MAX_SALARY, SRC_FILE_NAME
FROM   SALES_DEV.RAW.JOBS
WHERE  JOB_ID IN ('IT_PROG', 'DE_ENG');

-- 4d. Both families from the Day 2 JSON
SELECT * FROM SALES_DEV.RAW.V_FAMILY_CHILDREN ORDER BY PARENT_NAME, CHILD_NAME;

-- 5. Validate the Day 2 load, then archive the validated files
-- Validate what this run loaded
CALL SALES_DEV.RAW.SP_VALIDATE_LOAD();

-- Validation summary per table for the latest validation run
SELECT TABLE_NAME,
       COUNT(*)                                         AS CHECKS,
       COUNT_IF(STATUS = 'PASS')                        AS PASSED,
       COUNT_IF(STATUS = 'FAIL' AND SEVERITY = 'ERROR') AS FAILED_BLOCKING,
       COUNT_IF(STATUS = 'FAIL' AND SEVERITY = 'WARN')  AS FAILED_WARNING,
       COUNT_IF(STATUS = 'ERROR')                       AS COULD_NOT_RUN
FROM   SALES_DEV.AUDIT.VALIDATION_RESULTS
WHERE  VALIDATION_RUN_ID = (SELECT VALIDATION_RUN_ID FROM SALES_DEV.AUDIT.VALIDATION_RESULTS
                            ORDER BY CHECKED_AT DESC LIMIT 1)
GROUP  BY TABLE_NAME
ORDER  BY TABLE_NAME;

-- Row-count check per table: file rows vs table rows
SELECT TABLE_NAME, FILE_NAME, EXPECTED_VALUE AS FILE_ROWS, ACTUAL_VALUE AS TABLE_ROWS, STATUS
FROM   SALES_DEV.AUDIT.VALIDATION_RESULTS
WHERE  RULE_TYPE = 'ROW_COUNT'
  AND  VALIDATION_RUN_ID = (SELECT VALIDATION_RUN_ID FROM SALES_DEV.AUDIT.VALIDATION_RESULTS
                            ORDER BY CHECKED_AT DESC LIMIT 1)
ORDER  BY TABLE_NAME;

-- Anything that did not pass, with the SQL that found it
SELECT TABLE_NAME, RULE_TYPE, COLUMN_NAME, SEVERITY, EXPECTED_VALUE, ACTUAL_VALUE, STATUS, ERROR_MESSAGE, CHECK_SQL
FROM   SALES_DEV.AUDIT.VALIDATION_RESULTS
WHERE  STATUS <> 'PASS'
  AND  VALIDATION_RUN_ID = (SELECT VALIDATION_RUN_ID FROM SALES_DEV.AUDIT.VALIDATION_RESULTS
                            ORDER BY CHECKED_AT DESC LIMIT 1)
ORDER  BY SEVERITY, TABLE_NAME;

-- Archive only the files that loaded and passed validation
CALL SALES_DEV.RAW.SP_ARCHIVE_FILES();

-- What was archived or skipped in the latest archive run
SELECT TABLE_NAME, ACTION, FILE_NAME, TARGET_PATH, REASON, ACTION_TS
FROM   SALES_DEV.AUDIT.ARCHIVE_LOG
WHERE  LOAD_RUN_ID = (SELECT LOAD_RUN_ID FROM SALES_DEV.AUDIT.ARCHIVE_LOG ORDER BY ACTION_TS DESC LIMIT 1)
ORDER  BY ACTION, TABLE_NAME;

LIST @SALES_DEV.RAW.STG_RAW_FILES PATTERN = '.*archive/.*';     -- archived files
LIST @SALES_DEV.RAW.STG_RAW_FILES;        -- landing area: only files not yet archived

-- 6. Re-run: NO_NEW_FILES for every table
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();

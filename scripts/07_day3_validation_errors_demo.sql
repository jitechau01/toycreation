/* =============================================================================
   Script 07 : Day 3 - validation failures demo
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   Day 3 files carry deliberate data problems. Every file still loads, then
   validation catches each problem and archiving skips the affected files.
   Planted problems (see the web guide for the full list):
     COUNTRIES   region 9 does not exist                  -> LOOKUP        (ERROR)
     LOCATIONS   ID 'L3600' is not a number (row rejected) -> ROW_COUNT     (ERROR)
     JOB_HISTORY END_DATE 2026/11/31 (row rejected)        -> DATE_FORMAT + ROW_COUNT (ERROR)
     EMPLOYEES   blank email / hire date 2030 / dept 999   -> NOT_NULL, DATE_RANGE (ERROR), LOOKUP (WARN)
     USERS       31-12-1990 / Instagram / born 1850        -> DATE_FORMAT, ALLOWED_VALUES (ERROR), DATE_RANGE (WARN)
     ORDERS      no user / product 999 / order in 2030     -> NOT_NULL, LOOKUP, DATE_RANGE (ERROR)
     REVIEWS     product 999                               -> LOOKUP (WARN only: still archived)
     REGIONS, DEPARTMENTS, JOBS, PRODUCTS, FAMILY_RAW      -> clean
   ============================================================================= */

-- 0. Let LOCATIONS and JOB_HISTORY skip their bad row instead of failing the whole load
UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET ON_ERROR = 'CONTINUE' WHERE TABLE_NAME IN ('LOCATIONS', 'JOB_HISTORY');

-- 1. Upload Day 3 files and route them
PUT 'file://C:/snowflake_files/daily/20261107/*.csv'     @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
PUT 'file://C:/snowflake_files/daily/20261107/*.json'    @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
PUT 'file://C:/snowflake_files/daily/20261107/*.parquet' @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = FALSE OVERWRITE = TRUE;
CALL SALES_DEV.RAW.SP_ROUTE_LANDING_FILES();

-- 2. Load: 10 tables SUCCESS, LOCATIONS + JOB_HISTORY LOADED_WITH_ERRORS
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();
SELECT LOAD_DATE, FILE_DATE, TABLE_NAME, LOAD_TYPE, STATUS, FILE_NAME, ROWS_LOADED, ERRORS_SEEN, ERROR_MESSAGE
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
WHERE  RUN_ID = (SELECT RUN_ID FROM SALES_DEV.AUDIT.LOAD_AUDIT ORDER BY START_TS DESC LIMIT 1)
ORDER  BY TABLE_NAME;

-- 2b. The rows COPY rejected, straight from the saved COPY output
SELECT a.TABLE_NAME, f.value:file::STRING AS FILE, f.value:errors_seen::NUMBER AS ERRORS,
       f.value:first_error::STRING AS FIRST_ERROR, f.value:first_error_line::NUMBER AS LINE
FROM   SALES_DEV.AUDIT.LOAD_AUDIT a, LATERAL FLATTEN(INPUT => a.COPY_RESULT) f
WHERE  a.RUN_ID = (SELECT RUN_ID FROM SALES_DEV.AUDIT.LOAD_AUDIT ORDER BY START_TS DESC LIMIT 1)
  AND  a.STATUS = 'LOADED_WITH_ERRORS';

-- 3. Validate
CALL SALES_DEV.RAW.SP_VALIDATE_LOAD();     -- blocked_tables: COUNTRIES, EMPLOYEES, JOB_HISTORY, LOCATIONS, ORDERS, USERS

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

-- 4. Look at the bad rows themselves (the CHECK_SQL column holds the exact query for each check)
SELECT EMPLOYEE_ID, FIRST_NAME, EMAIL, HIRE_DATE, DEPARTMENT_ID FROM SALES_DEV.RAW.EMPLOYEES WHERE EMPLOYEE_ID >= 304;
SELECT ID, NAME, BIRTH_DATE, SOURCE                         FROM SALES_DEV.RAW.USERS     WHERE ID >= 2509;   -- 2509: BIRTH_DATE is NULL (bad source date)
SELECT ID, USER_ID, PRODUCT_ID, CREATED_AT                  FROM SALES_DEV.RAW.ORDERS    WHERE ID >= 2156;
SELECT COUNTRY_ID, COUNTRY_NAME, REGION_ID                  FROM SALES_DEV.RAW.COUNTRIES WHERE COUNTRY_ID = 'XX';

-- 5. Archive: only the clean tables (and REVIEWS, which has a WARN only) are archived
CALL SALES_DEV.RAW.SP_ARCHIVE_FILES();

-- What was archived or skipped in the latest archive run
SELECT TABLE_NAME, ACTION, FILE_NAME, TARGET_PATH, REASON, ACTION_TS
FROM   SALES_DEV.AUDIT.ARCHIVE_LOG
WHERE  LOAD_RUN_ID = (SELECT LOAD_RUN_ID FROM SALES_DEV.AUDIT.ARCHIVE_LOG ORDER BY ACTION_TS DESC LIMIT 1)
ORDER  BY ACTION, TABLE_NAME;

LIST @SALES_DEV.RAW.STG_RAW_FILES PATTERN = '.*archive/.*';     -- archived files
LIST @SALES_DEV.RAW.STG_RAW_FILES;        -- landing area: only files not yet archived

-- 6. Put ON_ERROR back
UPDATE SALES_DEV.AUDIT.LOAD_CONFIG SET ON_ERROR = 'ABORT_STATEMENT' WHERE TABLE_NAME IN ('LOCATIONS', 'JOB_HISTORY');

/* ---------------------------------------------------------------------------
   7. FIX AND RELOAD ONE TABLE: the source re-sends a corrected countries file
      with a later timestamp (12:00). Load -> validate -> archive for COUNTRIES.
   --------------------------------------------------------------------------- */

PUT 'file://C:/snowflake_files/daily/20261107_fix/countries_20261107_120000.csv' @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = TRUE OVERWRITE = TRUE;
CALL SALES_DEV.RAW.SP_ROUTE_LANDING_FILES();
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES('COUNTRIES');     -- picks the 120000 file (latest)
CALL SALES_DEV.RAW.SP_VALIDATE_LOAD();                 -- COUNTRIES now passes
CALL SALES_DEV.RAW.SP_ARCHIVE_FILES();                 -- the fixed file is archived

SELECT COUNTRY_ID, COUNTRY_NAME, REGION_ID FROM SALES_DEV.RAW.COUNTRIES WHERE COUNTRY_ID IN ('XX', 'SA');   -- SA only

-- The rejected 060000 file is still in the landing area; remove it once the fix is confirmed
REMOVE @SALES_DEV.RAW.STG_RAW_FILES/countries/countries_20261107_060000.csv.gz;

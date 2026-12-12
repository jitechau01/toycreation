/* =============================================================================
   Script 04 : Validation + archive framework
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   VALIDATION_RULES   - rules as data: ROW_COUNT, NOT_NULL, DATE_FORMAT, TIMESTAMP_FORMAT,
                        DATE_RANGE, ALLOWED_VALUES, LOOKUP; severity ERROR or WARN
   VALIDATION_RESULTS - one row per rule per table per validation run
   ARCHIVE_LOG        - every file archived, skipped or purged
   SP_VALIDATE_LOAD   - runs the rules against the files of one load run
   SP_ARCHIVE_FILES   - archives ONLY files that loaded (SUCCESS) and passed every ERROR rule

   Daily order: route -> load -> validate -> archive
   ============================================================================= */

/* ---------------------------------------------------------------------------
   1. VALIDATION RULES (edit, add or switch off rows - no code change)
   --------------------------------------------------------------------------- */

CREATE OR REPLACE TABLE SALES_DEV.AUDIT.VALIDATION_RULES (
    RULE_ID       NUMBER AUTOINCREMENT START 1 INCREMENT 1,
    TABLE_NAME    VARCHAR(100)  NOT NULL,
    RULE_TYPE     VARCHAR(30)   NOT NULL,   -- ROW_COUNT | NOT_NULL | DATE_FORMAT | TIMESTAMP_FORMAT
                                            -- | DATE_RANGE | ALLOWED_VALUES | LOOKUP
    COLUMN_NAME   VARCHAR(100),             -- target column checked
    SOURCE_EXPR   VARCHAR(200),             -- *_FORMAT rules: raw value in the staged file ($6, $1:birth_date)
    RULE_VALUE    VARCHAR(2000),            -- format / 'min|max' / 'a,b,c' / 'DB.SCHEMA.TABLE.COLUMN'
    SEVERITY      VARCHAR(10)   DEFAULT 'ERROR',   -- ERROR blocks archiving, WARN only reports
    RULE_DESC     VARCHAR(500),
    IS_ACTIVE     BOOLEAN       DEFAULT TRUE
);

-- 1. ROW_COUNT: rows in the staged file = rows loaded from it (every table)
INSERT INTO SALES_DEV.AUDIT.VALIDATION_RULES (TABLE_NAME, RULE_TYPE, SEVERITY, RULE_DESC)
SELECT TABLE_NAME, 'ROW_COUNT', 'ERROR', 'Source file rows = target table rows'
FROM   SALES_DEV.AUDIT.LOAD_CONFIG;

-- 2. NOT_NULL on LOAD_TS: the column default was applied (every table)
INSERT INTO SALES_DEV.AUDIT.VALIDATION_RULES (TABLE_NAME, RULE_TYPE, COLUMN_NAME, SEVERITY, RULE_DESC)
SELECT TABLE_NAME, 'NOT_NULL', 'LOAD_TS', 'ERROR', 'Default value applied to LOAD_TS'
FROM   SALES_DEV.AUDIT.LOAD_CONFIG;

-- 3. Table-specific rules
INSERT INTO SALES_DEV.AUDIT.VALIDATION_RULES
    (TABLE_NAME, RULE_TYPE, COLUMN_NAME, SOURCE_EXPR, RULE_VALUE, SEVERITY, RULE_DESC)
VALUES
-- ---------- NOT_NULL: mandatory columns ----------
('REGIONS',     'NOT_NULL', 'REGION_ID',       NULL, NULL, 'ERROR', 'Key is mandatory'),
('REGIONS',     'NOT_NULL', 'REGION_NAME',     NULL, NULL, 'ERROR', 'Name is mandatory'),
('COUNTRIES',   'NOT_NULL', 'COUNTRY_ID',      NULL, NULL, 'ERROR', 'Key is mandatory'),
('COUNTRIES',   'NOT_NULL', 'REGION_ID',       NULL, NULL, 'ERROR', 'Every country has a region'),
('LOCATIONS',   'NOT_NULL', 'LOCATION_ID',     NULL, NULL, 'ERROR', 'Key is mandatory'),
('LOCATIONS',   'NOT_NULL', 'CITY',            NULL, NULL, 'ERROR', 'City is mandatory'),
('LOCATIONS',   'NOT_NULL', 'COUNTRY_ID',      NULL, NULL, 'ERROR', 'Every location has a country'),
('DEPARTMENTS', 'NOT_NULL', 'DEPARTMENT_ID',   NULL, NULL, 'ERROR', 'Key is mandatory'),
('DEPARTMENTS', 'NOT_NULL', 'DEPARTMENT_NAME', NULL, NULL, 'ERROR', 'Name is mandatory'),
('JOBS',        'NOT_NULL', 'JOB_ID',          NULL, NULL, 'ERROR', 'Key is mandatory'),
('JOBS',        'NOT_NULL', 'JOB_TITLE',       NULL, NULL, 'ERROR', 'Title is mandatory'),
('JOB_HISTORY', 'NOT_NULL', 'EMPLOYEE_ID',     NULL, NULL, 'ERROR', 'Employee is mandatory'),
('JOB_HISTORY', 'NOT_NULL', 'START_DATE',      NULL, NULL, 'ERROR', 'Start date is mandatory'),
('EMPLOYEES',   'NOT_NULL', 'EMPLOYEE_ID',     NULL, NULL, 'ERROR', 'Key is mandatory'),
('EMPLOYEES',   'NOT_NULL', 'EMAIL',           NULL, NULL, 'ERROR', 'Email is mandatory'),
('EMPLOYEES',   'NOT_NULL', 'HIRE_DATE',       NULL, NULL, 'ERROR', 'Hire date is mandatory'),
('EMPLOYEES',   'NOT_NULL', 'JOB_ID',          NULL, NULL, 'ERROR', 'Job is mandatory'),
('USERS',       'NOT_NULL', 'ID',              NULL, NULL, 'ERROR', 'Key is mandatory'),
('USERS',       'NOT_NULL', 'EMAIL',           NULL, NULL, 'ERROR', 'Email is mandatory'),
('PRODUCTS',    'NOT_NULL', 'ID',              NULL, NULL, 'ERROR', 'Key is mandatory'),
('PRODUCTS',    'NOT_NULL', 'PRICE',           NULL, NULL, 'ERROR', 'Price is mandatory'),
('ORDERS',      'NOT_NULL', 'ID',              NULL, NULL, 'ERROR', 'Key is mandatory'),
('ORDERS',      'NOT_NULL', 'USER_ID',         NULL, NULL, 'ERROR', 'Every order has a user'),
('ORDERS',      'NOT_NULL', 'PRODUCT_ID',      NULL, NULL, 'ERROR', 'Every order has a product'),
('ORDERS',      'NOT_NULL', 'QUANTITY',        NULL, NULL, 'ERROR', 'Quantity is mandatory'),
('REVIEWS',     'NOT_NULL', 'ID',              NULL, NULL, 'ERROR', 'Key is mandatory'),
('REVIEWS',     'NOT_NULL', 'RATING',          NULL, NULL, 'ERROR', 'Rating is mandatory'),
('FAMILY_RAW',  'NOT_NULL', 'RAW_DATA',        NULL, NULL, 'ERROR', 'JSON document is present'),

-- ---------- DATE_FORMAT / TIMESTAMP_FORMAT: raw value in the file is a valid date/timestamp ----------
('JOB_HISTORY', 'DATE_FORMAT',      'START_DATE', '$2',            'YYYY-MM-DD', 'ERROR', 'Source START_DATE is YYYY-MM-DD'),
('JOB_HISTORY', 'DATE_FORMAT',      'END_DATE',   '$3',            'YYYY-MM-DD', 'ERROR', 'Source END_DATE is YYYY-MM-DD'),
('EMPLOYEES',   'DATE_FORMAT',      'HIRE_DATE',  '$6',            'YYYY-MM-DD', 'ERROR', 'Source HIRE_DATE is YYYY-MM-DD'),
('USERS',       'DATE_FORMAT',      'BIRTH_DATE', '$1:birth_date', 'YYYY-MM-DD', 'ERROR', 'Source birth_date is YYYY-MM-DD (load uses TRY_TO_DATE, so a bad value would silently become NULL)'),
('USERS',       'TIMESTAMP_FORMAT', 'CREATED_AT', '$1:created_at', NULL,         'ERROR', 'Source created_at is a valid timestamp'),
('PRODUCTS',    'TIMESTAMP_FORMAT', 'CREATED_AT', '$1:created_at', NULL,         'ERROR', 'Source created_at is a valid timestamp'),
('ORDERS',      'TIMESTAMP_FORMAT', 'CREATED_AT', '$1:created_at', NULL,         'ERROR', 'Source created_at is a valid timestamp'),
('REVIEWS',     'TIMESTAMP_FORMAT', 'CREATED_AT', '$1:created_at', NULL,         'ERROR', 'Source created_at is a valid timestamp'),

-- ---------- DATE_RANGE: plausible dates ('min|max', TODAY = current date) ----------
('EMPLOYEES',   'DATE_RANGE', 'HIRE_DATE',  NULL, '1990-01-01|TODAY', 'ERROR', 'No hire date in the future'),
('JOB_HISTORY', 'DATE_RANGE', 'START_DATE', NULL, '1990-01-01|TODAY', 'ERROR', 'No start date in the future'),
('USERS',       'DATE_RANGE', 'BIRTH_DATE', NULL, '1900-01-01|TODAY', 'WARN',  'Birth date is plausible'),
('ORDERS',      'DATE_RANGE', 'CREATED_AT', NULL, '2010-01-01|TODAY', 'ERROR', 'No order in the future'),

-- ---------- ALLOWED_VALUES: pre-defined value lists ----------
('USERS',       'ALLOWED_VALUES', 'SOURCE',   NULL, 'Organic,Google,Facebook,Twitter,Affiliate', 'ERROR', 'Known acquisition channel'),
('PRODUCTS',    'ALLOWED_VALUES', 'CATEGORY', NULL, 'Gadget,Widget,Gizmo,Doohickey',             'ERROR', 'Known product category'),
('REVIEWS',     'ALLOWED_VALUES', 'RATING',   NULL, '1,2,3,4,5',                                 'ERROR', 'Rating is 1 to 5'),

-- ---------- LOOKUP: value exists in a reference table (pre-defined values from another table) ----------
('COUNTRIES',   'LOOKUP', 'REGION_ID',     NULL, 'SALES_DEV.RAW.REGIONS.REGION_ID',         'ERROR', 'Region exists'),
('LOCATIONS',   'LOOKUP', 'COUNTRY_ID',    NULL, 'SALES_DEV.RAW.COUNTRIES.COUNTRY_ID',      'ERROR', 'Country exists'),
('DEPARTMENTS', 'LOOKUP', 'LOCATION_ID',   NULL, 'SALES_DEV.RAW.LOCATIONS.LOCATION_ID',     'ERROR', 'Location exists'),
('EMPLOYEES',   'LOOKUP', 'JOB_ID',        NULL, 'SALES_DEV.RAW.JOBS.JOB_ID',               'ERROR', 'Job exists'),
('EMPLOYEES',   'LOOKUP', 'DEPARTMENT_ID', NULL, 'SALES_DEV.RAW.DEPARTMENTS.DEPARTMENT_ID', 'WARN',  'Department exists'),
('JOB_HISTORY', 'LOOKUP', 'JOB_ID',        NULL, 'SALES_DEV.RAW.JOBS.JOB_ID',               'WARN',  'Job exists'),
('ORDERS',      'LOOKUP', 'USER_ID',       NULL, 'SALES_DEV.RAW.USERS.ID',                  'ERROR', 'User exists'),
('ORDERS',      'LOOKUP', 'PRODUCT_ID',    NULL, 'SALES_DEV.RAW.PRODUCTS.ID',               'ERROR', 'Product exists'),
('REVIEWS',     'LOOKUP', 'PRODUCT_ID',    NULL, 'SALES_DEV.RAW.PRODUCTS.ID',               'WARN',  'Product exists');

SELECT RULE_TYPE, COUNT(*) AS RULES FROM SALES_DEV.AUDIT.VALIDATION_RULES GROUP BY 1 ORDER BY 1;

/* ---------------------------------------------------------------------------
   2. VALIDATION RESULTS + ARCHIVE LOG
   --------------------------------------------------------------------------- */

CREATE OR REPLACE TABLE SALES_DEV.AUDIT.VALIDATION_RESULTS (
    VALIDATION_RUN_ID VARCHAR(50),
    LOAD_RUN_ID       VARCHAR(50),     -- LOAD_AUDIT.RUN_ID that was validated
    CHECK_DATE        DATE,
    TABLE_NAME        VARCHAR(100),
    FILE_NAME         VARCHAR(500),
    RULE_ID           NUMBER,
    RULE_TYPE         VARCHAR(30),
    COLUMN_NAME       VARCHAR(100),
    SEVERITY          VARCHAR(10),
    EXPECTED_VALUE    NUMBER,          -- ROW_COUNT: rows in the file; other rules: 0 bad rows
    ACTUAL_VALUE      NUMBER,          -- ROW_COUNT: rows in the table; other rules: bad rows found
    STATUS            VARCHAR(10),     -- PASS / FAIL / ERROR (check could not run)
    ERROR_MESSAGE     VARCHAR(4000),
    CHECK_SQL         VARCHAR(8000),
    CHECKED_AT        TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.AUDIT.ARCHIVE_LOG (
    LOAD_RUN_ID   VARCHAR(50),
    TABLE_NAME    VARCHAR(100),
    ACTION        VARCHAR(20),         -- ARCHIVED / SKIPPED / PURGED
    FILE_NAME     VARCHAR(500),
    TARGET_PATH   VARCHAR(500),
    REASON        VARCHAR(500),
    ACTION_TS     TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

/* ---------------------------------------------------------------------------
   3. VALIDATION PROCEDURE
   --------------------------------------------------------------------------- */

CREATE OR REPLACE PROCEDURE SALES_DEV.RAW.SP_VALIDATE_LOAD(
    P_RUN_ID  VARCHAR DEFAULT NULL       -- NULL = latest load run that loaded something
)
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Runs VALIDATION_RULES against the files loaded in one load run; logs to VALIDATION_RESULTS'
EXECUTE AS CALLER
AS
$$
DECLARE
    v_load_run   VARCHAR;
    v_val_run    VARCHAR DEFAULT UUID_STRING();
    v_tbl        VARCHAR;
    v_file       VARCHAR;
    v_base       VARCHAR;
    v_type       VARCHAR;
    v_col        VARCHAR;
    v_src        VARCHAR;     -- staged file as a query source
    v_rows       VARCHAR;     -- FROM/WHERE for the rows loaded from that file
    v_sql        VARCHAR;
    v_log_sql    VARCHAR;
    v_q          VARCHAR;
    v_expected   NUMBER;
    v_actual     NUMBER;
    v_status     VARCHAR;
    v_err        VARCHAR;
    v_checks     NUMBER DEFAULT 0;
    v_blocking   NUMBER DEFAULT 0;
    v_warnings   NUMBER DEFAULT 0;
    v_failed_tbl ARRAY;
    v_rule_id    NUMBER;
    v_sev        VARCHAR;
BEGIN
    IF (P_RUN_ID IS NULL) THEN
        SELECT RUN_ID INTO :v_load_run
        FROM   SALES_DEV.AUDIT.LOAD_AUDIT
        WHERE  STATUS = 'SUCCESS'
        ORDER  BY START_TS DESC
        LIMIT  1;
    ELSE
        v_load_run := P_RUN_ID;
    END IF;

    -- every active rule for every table loaded (SUCCESS) in that run
    LET rs RESULTSET := (
        SELECT a.TABLE_NAME, a.FILE_NAME, c.FILE_FORMAT,
               r.RULE_ID, UPPER(r.RULE_TYPE) AS RULE_TYPE, r.COLUMN_NAME, r.SOURCE_EXPR, r.RULE_VALUE,
               UPPER(COALESCE(r.SEVERITY, 'ERROR')) AS SEVERITY
        FROM   SALES_DEV.AUDIT.LOAD_AUDIT a
        JOIN   SALES_DEV.AUDIT.LOAD_CONFIG c      ON c.TABLE_NAME = a.TABLE_NAME
        JOIN   SALES_DEV.AUDIT.VALIDATION_RULES r ON r.TABLE_NAME = a.TABLE_NAME AND r.IS_ACTIVE
        WHERE  a.RUN_ID = :v_load_run
          AND  a.STATUS IN ('SUCCESS', 'LOADED_WITH_ERRORS')   -- rows rejected? ROW_COUNT will show it
          AND  a.FILE_NAME IS NOT NULL
        ORDER  BY a.TABLE_NAME, r.RULE_ID
    );
    LET c1 CURSOR FOR rs;

    FOR rec IN c1 DO
        v_checks   := v_checks + 1;
        v_tbl      := rec.TABLE_NAME;
        v_file     := rec.FILE_NAME;
        v_base     := SPLIT_PART(rec.FILE_NAME, '/', -1);
        v_type     := rec.RULE_TYPE;
        v_col      := rec.COLUMN_NAME;
        v_rule_id  := rec.RULE_ID;
        v_sev      := rec.SEVERITY;
        v_expected := 0;
        v_actual   := NULL;
        v_err      := NULL;
        v_sql      := NULL;

        v_src  := '@SALES_DEV.RAW.STG_RAW_FILES/' || v_file
               || ' (FILE_FORMAT => ''SALES_DEV.RAW.' || rec.FILE_FORMAT || ''')';
        v_rows := ' FROM SALES_DEV.RAW.' || v_tbl || ' t'
               || ' WHERE SPLIT_PART(t.SRC_FILE_NAME, ''/'', -1) = ''' || v_base || '''';

        BEGIN
            IF (v_type = 'ROW_COUNT') THEN
                -- expected = rows in the staged file, actual = rows in the table from that file
                v_sql := 'SELECT COUNT(*) FROM ' || v_src;
                EXECUTE IMMEDIATE :v_sql;
                v_q := SQLID;
                SELECT $1 INTO :v_expected FROM TABLE(RESULT_SCAN(:v_q));

                v_sql := 'SELECT COUNT(*)' || v_rows;
                EXECUTE IMMEDIATE :v_sql;
                v_q := SQLID;
                SELECT $1 INTO :v_actual FROM TABLE(RESULT_SCAN(:v_q));

                v_log_sql := 'SELECT COUNT(*) FROM ' || v_src || ' ;  SELECT COUNT(*)' || v_rows;
                v_status  := IFF(v_actual = v_expected, 'PASS', 'FAIL');
            ELSE
                -- every other rule counts the bad rows; 0 = PASS
                v_sql := CASE v_type
                    WHEN 'NOT_NULL' THEN
                        'SELECT COUNT(*)' || v_rows || ' AND t.' || v_col || ' IS NULL'
                    WHEN 'DATE_FORMAT' THEN
                        'SELECT COUNT(*) FROM ' || v_src || ' WHERE ' || rec.SOURCE_EXPR || ' IS NOT NULL'
                        || ' AND TRY_TO_DATE(' || rec.SOURCE_EXPR || '::STRING, ''' || rec.RULE_VALUE || ''') IS NULL'
                    WHEN 'TIMESTAMP_FORMAT' THEN
                        'SELECT COUNT(*) FROM ' || v_src || ' WHERE ' || rec.SOURCE_EXPR || ' IS NOT NULL'
                        || ' AND TRY_TO_TIMESTAMP(' || rec.SOURCE_EXPR || '::STRING'
                        || IFF(rec.RULE_VALUE IS NULL, '', ', ''' || rec.RULE_VALUE || '''') || ') IS NULL'
                    WHEN 'DATE_RANGE' THEN
                        'SELECT COUNT(*)' || v_rows || ' AND t.' || v_col || ' IS NOT NULL'
                        || ' AND t.' || v_col || '::DATE NOT BETWEEN ''' || SPLIT_PART(rec.RULE_VALUE, '|', 1) || '''::DATE AND '
                        || IFF(UPPER(SPLIT_PART(rec.RULE_VALUE, '|', 2)) = 'TODAY', 'CURRENT_DATE()',
                               '''' || SPLIT_PART(rec.RULE_VALUE, '|', 2) || '''::DATE')
                    WHEN 'ALLOWED_VALUES' THEN
                        'SELECT COUNT(*)' || v_rows || ' AND t.' || v_col || ' IS NOT NULL'
                        || ' AND t.' || v_col || '::STRING NOT IN'
                        || ' (SELECT TRIM(VALUE) FROM TABLE(SPLIT_TO_TABLE(''' || rec.RULE_VALUE || ''', '','')))'
                    WHEN 'LOOKUP' THEN
                        'SELECT COUNT(*)' || v_rows || ' AND t.' || v_col || ' IS NOT NULL'
                        || ' AND NOT EXISTS (SELECT 1 FROM ' || REGEXP_SUBSTR(rec.RULE_VALUE, '^(.*)[.][^.]+$', 1, 1, 'e', 1)
                        || ' r WHERE r.' || SPLIT_PART(rec.RULE_VALUE, '.', -1) || ' = t.' || v_col || ')'
                END;

                IF (v_sql IS NULL) THEN
                    v_status := 'ERROR';
                    v_err    := 'Unknown RULE_TYPE: ' || v_type;
                ELSE
                    EXECUTE IMMEDIATE :v_sql;
                    v_q := SQLID;
                    SELECT $1 INTO :v_actual FROM TABLE(RESULT_SCAN(:v_q));
                    v_status := IFF(v_actual = 0, 'PASS', 'FAIL');
                END IF;
                v_log_sql := v_sql;
            END IF;
        EXCEPTION
            WHEN OTHER THEN
                v_status  := 'ERROR';
                v_err     := SQLERRM;
                v_log_sql := v_sql;
        END;

        IF (v_status = 'ERROR' OR (v_status = 'FAIL' AND v_sev = 'ERROR')) THEN
            v_blocking := v_blocking + 1;
        ELSEIF (v_status = 'FAIL') THEN
            v_warnings := v_warnings + 1;
        END IF;

        INSERT INTO SALES_DEV.AUDIT.VALIDATION_RESULTS
            (VALIDATION_RUN_ID, LOAD_RUN_ID, CHECK_DATE, TABLE_NAME, FILE_NAME, RULE_ID, RULE_TYPE,
             COLUMN_NAME, SEVERITY, EXPECTED_VALUE, ACTUAL_VALUE, STATUS, ERROR_MESSAGE, CHECK_SQL)
        SELECT :v_val_run, :v_load_run, CURRENT_DATE(), :v_tbl, :v_file, :v_rule_id, :v_type,
               :v_col, :v_sev, :v_expected, :v_actual, :v_status, :v_err, :v_log_sql;
    END FOR;

    SELECT ARRAY_AGG(DISTINCT TABLE_NAME) INTO :v_failed_tbl
    FROM   SALES_DEV.AUDIT.VALIDATION_RESULTS
    WHERE  VALIDATION_RUN_ID = :v_val_run
      AND  (STATUS = 'ERROR' OR (STATUS = 'FAIL' AND SEVERITY = 'ERROR'));

    RETURN OBJECT_CONSTRUCT('validation_run_id', v_val_run,
                            'load_run_id',       v_load_run,
                            'checks',            v_checks,
                            'blocking_failures', v_blocking,
                            'warnings',          v_warnings,
                            'blocked_tables',    v_failed_tbl);
END;
$$;

/* ---------------------------------------------------------------------------
   4. ARCHIVE PROCEDURE  (folder: @STG_RAW_FILES/archive/<table>/)
   --------------------------------------------------------------------------- */

CREATE OR REPLACE PROCEDURE SALES_DEV.RAW.SP_ARCHIVE_FILES(
    P_RUN_ID      VARCHAR DEFAULT NULL,  -- NULL = latest load run that loaded something
    P_PURGE_DAYS  NUMBER  DEFAULT 30     -- delete archived files older than this (NULL = never)
)
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Archives files that loaded successfully AND passed validation; purges old archive files'
EXECUTE AS CALLER
AS
$$
DECLARE
    v_load_run  VARCHAR;
    v_tbl       VARCHAR;
    v_path      VARCHAR;
    v_dir       VARCHAR;
    v_base      VARCHAR;
    v_dest      VARCHAR;
    v_reason    VARCHAR;
    v_sql       VARCHAR;
    v_archived  ARRAY DEFAULT ARRAY_CONSTRUCT();
    v_skipped   ARRAY DEFAULT ARRAY_CONSTRUCT();
    v_purged    ARRAY DEFAULT ARRAY_CONSTRUCT();
BEGIN
    IF (P_RUN_ID IS NULL) THEN
        SELECT RUN_ID INTO :v_load_run
        FROM   SALES_DEV.AUDIT.LOAD_AUDIT
        WHERE  STATUS = 'SUCCESS'
        ORDER  BY START_TS DESC
        LIMIT  1;
    ELSE
        v_load_run := P_RUN_ID;
    END IF;

    ALTER STAGE SALES_DEV.RAW.STG_RAW_FILES REFRESH;

    -- files loaded in that run, with the result of their LATEST validation run
    LET rs RESULTSET := (
        WITH last_val AS (
            SELECT VALIDATION_RUN_ID
            FROM   SALES_DEV.AUDIT.VALIDATION_RESULTS
            WHERE  LOAD_RUN_ID = :v_load_run
            QUALIFY ROW_NUMBER() OVER (ORDER BY CHECKED_AT DESC) = 1
        ),
        val AS (
            SELECT r.TABLE_NAME,
                   COUNT(*) AS CHECKS,
                   COUNT_IF(r.STATUS = 'ERROR' OR (r.STATUS = 'FAIL' AND r.SEVERITY = 'ERROR')) AS BLOCKING
            FROM   SALES_DEV.AUDIT.VALIDATION_RESULTS r
            JOIN   last_val l ON l.VALIDATION_RUN_ID = r.VALIDATION_RUN_ID
            GROUP  BY r.TABLE_NAME
        )
        SELECT a.TABLE_NAME, d.RELATIVE_PATH,
               COALESCE(v.CHECKS, 0)   AS CHECKS,
               COALESCE(v.BLOCKING, 0) AS BLOCKING
        FROM   SALES_DEV.AUDIT.LOAD_AUDIT a
        JOIN   DIRECTORY(@SALES_DEV.RAW.STG_RAW_FILES) d ON d.RELATIVE_PATH = a.FILE_NAME
        LEFT JOIN val v ON v.TABLE_NAME = a.TABLE_NAME
        WHERE  a.RUN_ID = :v_load_run
          AND  a.STATUS IN ('SUCCESS', 'LOADED_WITH_ERRORS')
        ORDER  BY a.TABLE_NAME
    );
    LET c1 CURSOR FOR rs;

    FOR rec IN c1 DO
        v_tbl  := rec.TABLE_NAME;
        v_path := rec.RELATIVE_PATH;

        IF (rec.CHECKS = 0) THEN
            v_reason := 'not validated - run SP_VALIDATE_LOAD first';
        ELSEIF (rec.BLOCKING > 0) THEN
            v_reason := 'validation failed (' || rec.BLOCKING || ' blocking checks)';
        ELSE
            v_reason := NULL;
        END IF;

        IF (v_reason IS NOT NULL) THEN
            v_skipped := ARRAY_APPEND(v_skipped, v_tbl || ': ' || v_reason);
            INSERT INTO SALES_DEV.AUDIT.ARCHIVE_LOG (LOAD_RUN_ID, TABLE_NAME, ACTION, FILE_NAME, REASON)
            SELECT :v_load_run, :v_tbl, 'SKIPPED', :v_path, :v_reason;
        ELSE
            -- copy the file into the archive, then remove it from the landing stage
            v_dir  := COALESCE(REGEXP_SUBSTR(v_path, '^.*/'), '');
            v_base := SPLIT_PART(v_path, '/', -1);
            v_dest := '@SALES_DEV.RAW.STG_RAW_FILES/archive/' || LOWER(v_tbl) || '/';

            v_sql := 'COPY FILES INTO ' || v_dest
                  || ' FROM @SALES_DEV.RAW.STG_RAW_FILES/' || v_dir
                  || ' FILES = (''' || v_base || ''')';
            EXECUTE IMMEDIATE :v_sql;

            v_sql := 'REMOVE @SALES_DEV.RAW.STG_RAW_FILES/' || v_path;
            EXECUTE IMMEDIATE :v_sql;

            v_archived := ARRAY_APPEND(v_archived, v_path || ' -> ' || v_dest || v_base);
            INSERT INTO SALES_DEV.AUDIT.ARCHIVE_LOG (LOAD_RUN_ID, TABLE_NAME, ACTION, FILE_NAME, TARGET_PATH)
            SELECT :v_load_run, :v_tbl, 'ARCHIVED', :v_path, :v_dest || :v_base;
        END IF;
    END FOR;

    -- purge: archived files whose file date is older than P_PURGE_DAYS
    IF (P_PURGE_DAYS IS NOT NULL) THEN
        ALTER STAGE SALES_DEV.RAW.STG_RAW_FILES REFRESH;
        LET rs2 RESULTSET := (
        SELECT RELATIVE_PATH
        FROM   DIRECTORY(@SALES_DEV.RAW.STG_RAW_FILES)
        WHERE  STARTSWITH(RELATIVE_PATH, 'archive/')
          AND  TRY_TO_DATE(REGEXP_SUBSTR(RELATIVE_PATH, '[0-9]{8}'), 'YYYYMMDD')
               < DATEADD(DAY, -1 * :P_PURGE_DAYS, CURRENT_DATE())
        );
        LET c2 CURSOR FOR rs2;
        FOR p IN c2 DO
            v_path := p.RELATIVE_PATH;
            v_sql  := 'REMOVE @SALES_DEV.RAW.STG_RAW_FILES/' || v_path;
            EXECUTE IMMEDIATE :v_sql;
            v_purged := ARRAY_APPEND(v_purged, v_path);
            INSERT INTO SALES_DEV.AUDIT.ARCHIVE_LOG (LOAD_RUN_ID, ACTION, FILE_NAME, REASON)
            SELECT :v_load_run, 'PURGED', :v_path, 'older than ' || :P_PURGE_DAYS || ' days';
        END FOR;
    END IF;

    ALTER STAGE SALES_DEV.RAW.STG_RAW_FILES REFRESH;

    RETURN OBJECT_CONSTRUCT('load_run_id', v_load_run,
                            'archived',    v_archived,
                            'skipped',     v_skipped,
                            'purged',      v_purged);
END;
$$;

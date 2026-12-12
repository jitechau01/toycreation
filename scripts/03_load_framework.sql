/* =============================================================================
   Script 03 : Load framework - config, audit, load procedure
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   SALES_DEV.AUDIT.LOAD_CONFIG      - one row per table: stage path, format, mapping, load type
   SALES_DEV.AUDIT.LOAD_AUDIT       - one row per table per run
   SALES_DEV.RAW.SP_LOAD_RAW_FILES  - loads every active LOAD_CONFIG row

   LOAD_TYPE = TRUNCATE_LOAD (default): table is replaced by its LATEST staged file
               (latest = highest YYYYMMDD_HHMMSS in the file name); skipped when the
               table already holds that file; delete + load run in one transaction.
   LOAD_TYPE = APPEND: every staged file not loaded before is added.

   Usage:
     CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();               -- all tables
     CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES('ORDERS');       -- one table
     CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES('ORDERS', TRUE); -- force: reload even if unchanged
   ============================================================================= */

/* ---------------------------------------------------------------------------
   1. CONTROL TABLE
   --------------------------------------------------------------------------- */

CREATE OR REPLACE TABLE SALES_DEV.AUDIT.LOAD_CONFIG (
    TABLE_NAME      VARCHAR(100)  NOT NULL,
    STAGE_PATH      VARCHAR(200)  NOT NULL,   -- stage sub-folder holding this table's files
    FILE_FORMAT     VARCHAR(100)  NOT NULL,   -- file format name in SALES_DEV.RAW
    TARGET_COLUMNS  VARCHAR(4000) NOT NULL,   -- column list for COPY INTO
    SELECT_LIST     VARCHAR(8000) NOT NULL,   -- SELECT list on the staged file
    LOAD_TYPE       VARCHAR(20)   DEFAULT 'TRUNCATE_LOAD',    -- TRUNCATE_LOAD | APPEND
    ON_ERROR        VARCHAR(50)   DEFAULT 'ABORT_STATEMENT',  -- or CONTINUE / SKIP_FILE
    LOAD_ORDER      NUMBER(5,0)   DEFAULT 100,
    IS_ACTIVE       BOOLEAN       DEFAULT TRUE,
    CONSTRAINT PK_LOAD_CONFIG PRIMARY KEY (TABLE_NAME)
);

INSERT INTO SALES_DEV.AUDIT.LOAD_CONFIG
    (TABLE_NAME, STAGE_PATH, FILE_FORMAT, TARGET_COLUMNS, SELECT_LIST, LOAD_TYPE, ON_ERROR, LOAD_ORDER)
VALUES
-- ---------------- CSV ----------------
('REGIONS', 'regions/', 'FF_CSV',
 'REGION_ID, REGION_NAME, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, $2, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 10),

('COUNTRIES', 'countries/', 'FF_CSV',
 'COUNTRY_ID, COUNTRY_NAME, REGION_ID, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, $2, $3, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 20),

('LOCATIONS', 'locations/', 'FF_CSV',
 'LOCATION_ID, STREET_ADDRESS, POSTAL_CODE, CITY, STATE_PROVINCE, COUNTRY_ID, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, $2, $3, $4, $5, $6, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 30),

('DEPARTMENTS', 'departments/', 'FF_CSV',
 'DEPARTMENT_ID, DEPARTMENT_NAME, MANAGER_ID, LOCATION_ID, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, $2, $3, $4, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 40),

('JOBS', 'jobs/', 'FF_CSV',
 'JOB_ID, JOB_TITLE, MIN_SALARY, MAX_SALARY, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, $2, $3, $4, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 50),

('JOB_HISTORY', 'job_history/', 'FF_CSV',
 'EMPLOYEE_ID, START_DATE, END_DATE, JOB_ID, DEPARTMENT_ID, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, TO_DATE($2, ''YYYY-MM-DD''), TO_DATE($3, ''YYYY-MM-DD''), $4, $5, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 60),

('EMPLOYEES', 'employees/', 'FF_CSV',
 'EMPLOYEE_ID, FIRST_NAME, LAST_NAME, EMAIL, PHONE_NUMBER, HIRE_DATE, JOB_ID, SALARY, COMMISSION_PCT, MANAGER_ID, DEPARTMENT_ID, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, $2, $3, $4, $5, TO_DATE($6, ''YYYY-MM-DD''), $7, $8, $9, $10, $11, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 70),

-- ---------------- PARQUET ----------------
('USERS', 'users/', 'FF_PARQUET',
 'ID, CREATED_AT, NAME, EMAIL, CITY, STATE, ZIP, BIRTH_DATE, SOURCE, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1:id::NUMBER(19,0), $1:created_at::TIMESTAMP_NTZ(9), $1:name::VARCHAR, $1:email::VARCHAR, $1:city::VARCHAR, $1:state::VARCHAR, $1:zip::VARCHAR, TRY_TO_DATE($1:birth_date::VARCHAR), $1:source::VARCHAR, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 80),

('PRODUCTS', 'products/', 'FF_PARQUET',
 'ID, CREATED_AT, TITLE, CATEGORY, EAN, VENDOR, PRICE, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1:id::NUMBER(19,0), $1:created_at::TIMESTAMP_NTZ(9), $1:title::VARCHAR, $1:category::VARCHAR, $1:ean::VARCHAR, $1:vendor::VARCHAR, $1:price::NUMBER(18,6), METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 90),

('ORDERS', 'orders/', 'FF_PARQUET',
 'ID, CREATED_AT, USER_ID, PRODUCT_ID, QUANTITY, UNIT_PRICE, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1:id::NUMBER(19,0), $1:created_at::TIMESTAMP_NTZ(9), $1:user_id::NUMBER(19,0), $1:product_id::NUMBER(19,0), $1:quantity::NUMBER(10,0), $1:unit_price::NUMBER(18,6), METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 100),

('REVIEWS', 'reviews/', 'FF_PARQUET',
 'ID, CREATED_AT, REVIEWER, PRODUCT_ID, RATING, BODY, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1:id::NUMBER(19,0), $1:created_at::TIMESTAMP_NTZ(9), $1:reviewer::VARCHAR, $1:product_id::NUMBER(19,0), $1:rating::NUMBER(3,0), $1:body::VARCHAR, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 110),

-- ---------------- JSON ----------------
('FAMILY_RAW', 'family/', 'FF_JSON',
 'RAW_DATA, SRC_FILE_NAME, SRC_FILE_ROW_NUM',
 '$1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER',
 'TRUNCATE_LOAD', 'ABORT_STATEMENT', 120);

/* ---------------------------------------------------------------------------
   2. AUDIT TABLE
   --------------------------------------------------------------------------- */

CREATE OR REPLACE TABLE SALES_DEV.AUDIT.LOAD_AUDIT (
    RUN_ID          VARCHAR(50),
    LOAD_DATE       DATE,            -- calendar day the load ran
    FILE_DATE       DATE,            -- business date of the data (YYYYMMDD in the file name)
    TABLE_NAME      VARCHAR(100),
    LOAD_TYPE       VARCHAR(20),
    STATUS          VARCHAR(30),     -- SUCCESS / NO_NEW_FILES / NO_FILE_FOUND / LOADED_WITH_ERRORS / FAILED
    FILE_NAME       VARCHAR(500),    -- file loaded (TRUNCATE_LOAD: the latest file)
    FILES_LOADED    NUMBER(10,0),
    ROWS_LOADED     NUMBER(18,0),
    ERRORS_SEEN     NUMBER(18,0),
    QUERY_ID        VARCHAR(100),
    COPY_RESULT     VARIANT,         -- full COPY INTO output, per file
    ERROR_MESSAGE   VARCHAR(4000),
    COPY_SQL        VARCHAR(16000),
    START_TS        TIMESTAMP_LTZ,
    END_TS          TIMESTAMP_LTZ,
    EXECUTED_BY     VARCHAR(100) DEFAULT CURRENT_USER()
);

/* ---------------------------------------------------------------------------
   3. LOAD PROCEDURE  (note: COMMENT must come before EXECUTE AS)
   --------------------------------------------------------------------------- */

CREATE OR REPLACE PROCEDURE SALES_DEV.RAW.SP_LOAD_RAW_FILES(
    P_TABLE_NAME  VARCHAR DEFAULT 'ALL',
    P_FORCE       BOOLEAN DEFAULT FALSE
)
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Loads RAW tables from STG_RAW_FILES using SALES_DEV.AUDIT.LOAD_CONFIG; logs to LOAD_AUDIT'
EXECUTE AS CALLER
AS
$$
DECLARE
    v_run_id     VARCHAR       DEFAULT UUID_STRING();
    v_tbl        VARCHAR;
    v_fq_tbl     VARCHAR;
    v_src        VARCHAR;      -- STAGE_PATH from LOAD_CONFIG
    v_load_type  VARCHAR;
    v_file       VARCHAR;      -- latest staged file for the table
    v_loaded     VARCHAR;      -- file the table holds right now
    v_sql        VARCHAR;
    v_qid        VARCHAR;
    v_res        VARIANT;
    v_rows       NUMBER        DEFAULT 0;
    v_files      NUMBER        DEFAULT 0;
    v_errors     NUMBER        DEFAULT 0;
    v_status     VARCHAR;
    v_err        VARCHAR;
    v_start      TIMESTAMP_LTZ;
    v_ok         NUMBER        DEFAULT 0;
    v_fail       NUMBER        DEFAULT 0;
    v_cnt        NUMBER        DEFAULT 0;
    v_summary    ARRAY         DEFAULT ARRAY_CONSTRUCT();
BEGIN
    -- the directory table must see today's uploads before we pick the latest files
    ALTER STAGE SALES_DEV.RAW.STG_RAW_FILES REFRESH;

    LET rs RESULTSET := (
        SELECT TABLE_NAME, STAGE_PATH AS SRC, FILE_FORMAT, TARGET_COLUMNS, SELECT_LIST,
               UPPER(COALESCE(LOAD_TYPE, 'TRUNCATE_LOAD')) AS LOAD_TYPE,
               COALESCE(ON_ERROR, 'ABORT_STATEMENT')       AS ON_ERROR
        FROM   SALES_DEV.AUDIT.LOAD_CONFIG
        WHERE  IS_ACTIVE
          AND  (UPPER(:P_TABLE_NAME) = 'ALL' OR TABLE_NAME = UPPER(:P_TABLE_NAME))
        ORDER  BY LOAD_ORDER, TABLE_NAME
    );
    LET c1 CURSOR FOR rs;

    FOR rec IN c1 DO
        v_cnt       := v_cnt + 1;
        v_tbl       := rec.TABLE_NAME;
        v_fq_tbl    := 'SALES_DEV.RAW.' || v_tbl;
        v_src       := rec.SRC;
        v_load_type := rec.LOAD_TYPE;
        v_start     := CURRENT_TIMESTAMP();
        v_file      := NULL;
        v_loaded    := NULL;
        v_sql       := NULL;
        v_qid       := NULL;
        v_res       := NULL;
        v_err       := NULL;
        v_rows      := 0;
        v_files     := 0;
        v_errors    := 0;

        BEGIN
            IF (v_load_type = 'TRUNCATE_LOAD') THEN
                -- 1. latest file for this table: the highest YYYYMMDD_HHMMSS in the name
                SELECT MAX_BY(RELATIVE_PATH, REGEXP_SUBSTR(RELATIVE_PATH, '[0-9]{8}_[0-9]{6}'))
                  INTO :v_file
                  FROM DIRECTORY(@SALES_DEV.RAW.STG_RAW_FILES)
                 WHERE STARTSWITH(RELATIVE_PATH, :v_src);

                -- file the table holds right now (name only, without the folder)
                SELECT MAX(SPLIT_PART(SRC_FILE_NAME, '/', -1)) INTO :v_loaded FROM IDENTIFIER(:v_fq_tbl);

                IF (v_file IS NULL) THEN
                    -- nothing staged: fine if the table already holds data (its file was archived)
                    v_status := IFF(v_loaded IS NULL, 'NO_FILE_FOUND', 'NO_NEW_FILES');
                ELSE
                    -- 2. skip when the table already holds exactly this file
                    IF (COALESCE(v_loaded, '') = SPLIT_PART(v_file, '/', -1) AND NOT P_FORCE) THEN
                        v_status := 'NO_NEW_FILES';
                    ELSE
                        v_sql := 'COPY INTO ' || v_fq_tbl || ' (' || rec.TARGET_COLUMNS || ')'
                              || ' FROM (SELECT ' || rec.SELECT_LIST || ' FROM @SALES_DEV.RAW.STG_RAW_FILES)'
                              || ' FILES = (''' || v_file || ''')'
                              || ' FILE_FORMAT = (FORMAT_NAME = ''SALES_DEV.RAW.' || rec.FILE_FORMAT || ''')'
                              || ' ON_ERROR = ''' || rec.ON_ERROR || ''''
                              || ' FORCE = TRUE';

                        -- 3. delete + load in ONE transaction: if the load fails,
                        --    ROLLBACK brings the old rows back (table is never left empty)
                        BEGIN TRANSACTION;
                        DELETE FROM IDENTIFIER(:v_fq_tbl);
                        EXECUTE IMMEDIATE :v_sql;
                        v_qid := SQLID;
                        COMMIT;
                    END IF;
                END IF;
            ELSE
                -- APPEND: load every staged file not loaded before (Snowflake load history)
                v_sql := 'COPY INTO ' || v_fq_tbl || ' (' || rec.TARGET_COLUMNS || ')'
                      || ' FROM (SELECT ' || rec.SELECT_LIST
                      || ' FROM @SALES_DEV.RAW.STG_RAW_FILES/' || v_src || ')'
                      || ' FILE_FORMAT = (FORMAT_NAME = ''SALES_DEV.RAW.' || rec.FILE_FORMAT || ''')'
                      || ' ON_ERROR = ''' || rec.ON_ERROR || ''''
                      || IFF(P_FORCE, ' FORCE = TRUE', '');
                EXECUTE IMMEDIATE :v_sql;
                v_qid := SQLID;
            END IF;

            IF (v_qid IS NOT NULL) THEN
                -- read the COPY output whatever its shape (incl. "0 files processed")
                SELECT ARRAY_AGG(OBJECT_CONSTRUCT(*))
                  INTO :v_res
                  FROM TABLE(RESULT_SCAN(:v_qid));

                SELECT COALESCE(SUM(f.value:rows_loaded::NUMBER), 0),
                       COUNT_IF(f.value:status::STRING IN ('LOADED', 'PARTIALLY_LOADED')),
                       COALESCE(SUM(f.value:errors_seen::NUMBER), 0)
                  INTO :v_rows, :v_files, :v_errors
                  FROM TABLE(FLATTEN(INPUT => :v_res)) f;

                v_status := CASE
                                WHEN v_errors > 0 THEN 'LOADED_WITH_ERRORS'
                                WHEN v_files  = 0 THEN 'NO_NEW_FILES'
                                ELSE 'SUCCESS'
                            END;
            END IF;
            v_ok := v_ok + 1;
        EXCEPTION
            WHEN OTHER THEN
                v_err    := SQLERRM;
                ROLLBACK;                       -- undo the DELETE if the load failed
                v_status := 'FAILED';
                v_fail   := v_fail + 1;
        END;

        INSERT INTO SALES_DEV.AUDIT.LOAD_AUDIT
            (RUN_ID, LOAD_DATE, FILE_DATE, TABLE_NAME, LOAD_TYPE, STATUS, FILE_NAME,
             FILES_LOADED, ROWS_LOADED, ERRORS_SEEN,
             QUERY_ID, COPY_RESULT, ERROR_MESSAGE, COPY_SQL, START_TS, END_TS)
        SELECT :v_run_id,
               :v_start::DATE,
               TRY_TO_DATE(REGEXP_SUBSTR(:v_file, '[0-9]{8}'), 'YYYYMMDD'),
               :v_tbl, :v_load_type, :v_status, :v_file,
               :v_files, :v_rows, :v_errors,
               :v_qid, :v_res, :v_err, :v_sql, :v_start, CURRENT_TIMESTAMP();

        v_summary := ARRAY_APPEND(v_summary,
                        OBJECT_CONSTRUCT('table', v_tbl, 'load_type', v_load_type, 'status', v_status,
                                         'file', v_file, 'rows', v_rows, 'error_message', v_err));
    END FOR;

    IF (v_cnt = 0) THEN
        RETURN OBJECT_CONSTRUCT('run_id', v_run_id,
                                'message', 'No active LOAD_CONFIG entry for: ' || P_TABLE_NAME);
    END IF;

    RETURN OBJECT_CONSTRUCT('run_id',        v_run_id,
                            'tables_ok',     v_ok,
                            'tables_failed', v_fail,
                            'details',       v_summary);
END;
$$;

/* ---------------------------------------------------------------------------
   4. ROUTER: moves files uploaded to the stage root into their table folder
   --------------------------------------------------------------------------- */

CREATE OR REPLACE PROCEDURE SALES_DEV.RAW.SP_ROUTE_LANDING_FILES()
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Moves files from the stage root into their table folder, based on the file name'
EXECUTE AS CALLER
AS
$$
DECLARE
    v_sql     VARCHAR;
    v_folder  VARCHAR;
    v_cfg     NUMBER;
    v_moved   ARRAY DEFAULT ARRAY_CONSTRUCT();
    v_skipped ARRAY DEFAULT ARRAY_CONSTRUCT();
BEGIN
    -- the directory table must see the new uploads first
    ALTER STAGE SALES_DEV.RAW.STG_RAW_FILES REFRESH;

    LET rs RESULTSET := (
        SELECT RELATIVE_PATH
        FROM   DIRECTORY(@SALES_DEV.RAW.STG_RAW_FILES)
        WHERE  NOT CONTAINS(RELATIVE_PATH, '/')          -- root (landing) files only
        ORDER  BY RELATIVE_PATH
    );
    LET c1 CURSOR FOR rs;

    FOR r IN c1 DO
        -- strip timestamp + extension:  JOB_HISTORY_20261105_060000.csv.gz -> job_history
        -- (SPLIT_PART(name, '_', 1) would give 'job' - wrong for names that contain '_')
        v_folder := REGEXP_REPLACE(LOWER(r.RELATIVE_PATH), '_[0-9]{8}_[0-9]{6}[.].*$', '');

        -- move only files whose folder is a configured table folder
        SELECT COUNT(*) INTO :v_cfg
        FROM   SALES_DEV.AUDIT.LOAD_CONFIG
        WHERE  STAGE_PATH = :v_folder || '/';

        IF (v_cfg = 0) THEN
            v_skipped := ARRAY_APPEND(v_skipped, r.RELATIVE_PATH);
            CONTINUE;
        END IF;

        v_sql := 'COPY FILES INTO @SALES_DEV.RAW.STG_RAW_FILES/' || v_folder || '/'
              || ' FROM @SALES_DEV.RAW.STG_RAW_FILES'
              || ' FILES = (''' || r.RELATIVE_PATH || ''')';
        EXECUTE IMMEDIATE :v_sql;

        v_sql := 'REMOVE @SALES_DEV.RAW.STG_RAW_FILES/' || r.RELATIVE_PATH;
        EXECUTE IMMEDIATE :v_sql;

        v_moved := ARRAY_APPEND(v_moved, r.RELATIVE_PATH || ' -> ' || v_folder || '/');
    END FOR;

    RETURN OBJECT_CONSTRUCT('moved', v_moved, 'skipped_no_config', v_skipped);
END;
$$;

/* ---------------------------------------------------------------------------
   5. FILE-TO-TABLE MAP + LATEST FILE PER TABLE (run any time)
   --------------------------------------------------------------------------- */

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

/* =============================================================================
   Snowflake Mini Load Framework - ALL-IN-ONE (Stage-folder design (one folder per table), truncate & load)
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   Scripts 01 to 08 in run order. PUT needs SnowSQL / Snowflake CLI.
   ============================================================================= */

/* =============================================================================
   Script 01 : Database, schemas and RAW tables
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   SALES_DEV.RAW   - stage, file formats, RAW tables, load procedure
   SALES_DEV.AUDIT - load framework metadata (LOAD_CONFIG, LOAD_AUDIT)
   Every RAW table carries 3 audit columns filled during COPY:
     SRC_FILE_NAME (METADATA$FILENAME), SRC_FILE_ROW_NUM, LOAD_TS
   ============================================================================= */

-- Optional reset: drop everything this demo creates and start again
-- DROP SCHEMA IF EXISTS SALES_DEV.RAW   CASCADE;
-- DROP SCHEMA IF EXISTS SALES_DEV.AUDIT CASCADE;

CREATE DATABASE IF NOT EXISTS SALES_DEV;

CREATE SCHEMA IF NOT EXISTS SALES_DEV.RAW
    COMMENT = 'Landed data: stage, file formats, RAW tables, load procedure';

CREATE SCHEMA IF NOT EXISTS SALES_DEV.AUDIT
    COMMENT = 'Load framework metadata: LOAD_CONFIG + LOAD_AUDIT';

USE SCHEMA SALES_DEV.RAW;

/* ---------- HR tables (CSV) ---------- */

CREATE OR REPLACE TABLE SALES_DEV.RAW.REGIONS (
    REGION_ID          NUMBER(10,0),
    REGION_NAME        VARCHAR(50),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.COUNTRIES (
    COUNTRY_ID         VARCHAR(2),
    COUNTRY_NAME       VARCHAR(60),
    REGION_ID          NUMBER(10,0),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.LOCATIONS (
    LOCATION_ID        NUMBER(6,0),
    STREET_ADDRESS     VARCHAR(100),
    POSTAL_CODE        VARCHAR(20),      -- keeps leading zeros (00989)
    CITY               VARCHAR(50),
    STATE_PROVINCE     VARCHAR(50),
    COUNTRY_ID         VARCHAR(2),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.DEPARTMENTS (
    DEPARTMENT_ID      NUMBER(4,0),
    DEPARTMENT_NAME    VARCHAR(50),
    MANAGER_ID         NUMBER(6,0),      -- blank in file -> NULL
    LOCATION_ID        NUMBER(4,0),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.JOBS (
    JOB_ID             VARCHAR(10),
    JOB_TITLE          VARCHAR(50),
    MIN_SALARY         NUMBER(10,2),
    MAX_SALARY         NUMBER(10,2),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.JOB_HISTORY (
    EMPLOYEE_ID        NUMBER(6,0),
    START_DATE         DATE,
    END_DATE           DATE,
    JOB_ID             VARCHAR(10),
    DEPARTMENT_ID      NUMBER(4,0),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.EMPLOYEES (
    EMPLOYEE_ID        NUMBER(6,0),
    FIRST_NAME         VARCHAR(50),
    LAST_NAME          VARCHAR(50),
    EMAIL              VARCHAR(100),
    PHONE_NUMBER       VARCHAR(30),
    HIRE_DATE          DATE,
    JOB_ID             VARCHAR(10),
    SALARY             NUMBER(10,2),
    COMMISSION_PCT     NUMBER(4,2),
    MANAGER_ID         NUMBER(6,0),
    DEPARTMENT_ID      NUMBER(4,0),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

/* ---------- E-commerce tables (PARQUET) ---------- */

CREATE OR REPLACE TABLE SALES_DEV.RAW.USERS (
    ID                 NUMBER(19,0),
    CREATED_AT         TIMESTAMP_NTZ(9),
    NAME               VARCHAR(200),
    EMAIL              VARCHAR(200),
    CITY               VARCHAR(100),
    STATE              VARCHAR(10),
    ZIP                VARCHAR(10),
    BIRTH_DATE         DATE,
    SOURCE             VARCHAR(50),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.PRODUCTS (
    ID                 NUMBER(19,0),
    CREATED_AT         TIMESTAMP_NTZ(9),
    TITLE              VARCHAR(200),
    CATEGORY           VARCHAR(50),
    EAN                VARCHAR(20),
    VENDOR             VARCHAR(200),
    PRICE              NUMBER(18,6),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.ORDERS (
    ID                 NUMBER(19,0),
    CREATED_AT         TIMESTAMP_NTZ(9),
    USER_ID            NUMBER(19,0),
    PRODUCT_ID         NUMBER(19,0),
    QUANTITY           NUMBER(10,0),
    UNIT_PRICE         NUMBER(18,6),
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE SALES_DEV.RAW.REVIEWS (
    ID                 NUMBER(19,0),
    CREATED_AT         TIMESTAMP_NTZ(9),
    REVIEWER           VARCHAR(100),
    PRODUCT_ID         NUMBER(19,0),
    RATING             NUMBER(3,0),
    BODY               VARCHAR,
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

/* ---------- Semi-structured (JSON) ---------- */

CREATE OR REPLACE TABLE SALES_DEV.RAW.FAMILY_RAW (
    RAW_DATA           VARIANT,
    SRC_FILE_NAME      VARCHAR(500),
    SRC_FILE_ROW_NUM   NUMBER(10,0),
    LOAD_TS            TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP()
);

-- Helper views: read the JSON as rows and columns
CREATE OR REPLACE VIEW SALES_DEV.RAW.V_FAMILY_CHILDREN AS
SELECT
    f.RAW_DATA:fullName::STRING                         AS PARENT_NAME,
    f.RAW_DATA:age::NUMBER                              AS PARENT_AGE,
    f.RAW_DATA:phoneNumber.areaCode::STRING || '-' ||
    f.RAW_DATA:phoneNumber.subscriberNumber::STRING     AS PHONE,
    c.value:name::STRING                                AS CHILD_NAME,
    c.value:gender::STRING                              AS CHILD_GENDER,
    c.value:age::NUMBER                                 AS CHILD_AGE
FROM SALES_DEV.RAW.FAMILY_RAW f,
     LATERAL FLATTEN(INPUT => f.RAW_DATA:children) c;

CREATE OR REPLACE VIEW SALES_DEV.RAW.V_FAMILY_CITIES AS
SELECT
    f.RAW_DATA:fullName::STRING   AS PARENT_NAME,
    city.value:cityName::STRING   AS CITY_NAME,
    yr.value::NUMBER              AS YEAR_LIVED
FROM SALES_DEV.RAW.FAMILY_RAW f,
     LATERAL FLATTEN(INPUT => f.RAW_DATA:citiesLived) city,
     LATERAL FLATTEN(INPUT => city.value:yearsLived)  yr;

SHOW TABLES IN SCHEMA SALES_DEV.RAW;


/* =============================================================================
   Script 02 : File formats, landing stage, Day 1 upload
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   File naming convention: <table>_<YYYYMMDD>_<HHMMSS>.<ext>  (all lowercase or all UPPERCASE)
   Files are uploaded to the stage root, then routed to @STG_RAW_FILES/<table>/
   ============================================================================= */

USE SCHEMA SALES_DEV.RAW;

/* ---------------------------------------------------------------------------
   1. FILE FORMATS
   --------------------------------------------------------------------------- */

CREATE OR REPLACE FILE FORMAT SALES_DEV.RAW.FF_CSV
    TYPE                           = CSV
    FIELD_DELIMITER                = ','
    SKIP_HEADER                    = 1
    FIELD_OPTIONALLY_ENCLOSED_BY   = '"'
    TRIM_SPACE                     = TRUE
    EMPTY_FIELD_AS_NULL            = TRUE
    NULL_IF                        = ('', 'NULL', 'null')
    SKIP_BLANK_LINES               = TRUE
    ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE
    DATE_FORMAT                    = 'YYYY-MM-DD'
    ENCODING                       = 'UTF8'
    COMPRESSION                    = AUTO
    COMMENT                        = 'Comma separated, 1 header row';

-- PARQUET : USE_LOGICAL_TYPE makes timestamp/decimal columns arrive typed
CREATE OR REPLACE FILE FORMAT SALES_DEV.RAW.FF_PARQUET
    TYPE             = PARQUET
    COMPRESSION      = AUTO
    BINARY_AS_TEXT   = TRUE
    USE_LOGICAL_TYPE = TRUE
    COMMENT          = 'Parquet files';

-- JSON : works for a single object or an array of objects
CREATE OR REPLACE FILE FORMAT SALES_DEV.RAW.FF_JSON
    TYPE               = JSON
    COMPRESSION        = AUTO
    STRIP_OUTER_ARRAY  = TRUE
    STRIP_NULL_VALUES  = FALSE
    IGNORE_UTF8_ERRORS = FALSE
    COMMENT            = 'JSON files';

SHOW FILE FORMATS IN SCHEMA SALES_DEV.RAW;

/* ---------------------------------------------------------------------------
   2. LANDING STAGE
   --------------------------------------------------------------------------- */

CREATE OR REPLACE STAGE SALES_DEV.RAW.STG_RAW_FILES
    DIRECTORY  = (ENABLE = TRUE)
    ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
    COMMENT    = 'Landing stage for RAW files; one sub-folder per table (regions/, orders/, ...)';

/* ---------------------------------------------------------------------------
   3. UPLOAD DAY 1 FILES
   SnowSQL / Snowflake CLI (PUT does not run in a Snowsight worksheet).
   Upload ALL files in one go to the stage ROOT (landing area); Script 05 runs
   SP_ROUTE_LANDING_FILES, which moves each file into its table folder.
   Snowsight alternative: Stages > STG_RAW_FILES > "+ Files", path box EMPTY.
   Change C:/snowflake_files/ to your folder.
   --------------------------------------------------------------------------- */

PUT 'file://C:/snowflake_files/daily/20261105/*.csv'     @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
PUT 'file://C:/snowflake_files/daily/20261105/*.json'    @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
PUT 'file://C:/snowflake_files/daily/20261105/*.parquet' @SALES_DEV.RAW.STG_RAW_FILES AUTO_COMPRESS = FALSE OVERWRITE = TRUE;

-- Alternative: PUT each table straight into its folder (then no routing is needed)
-- PUT 'file://C:/snowflake_files/daily/20261105/regions_*.csv'       @SALES_DEV.RAW.STG_RAW_FILES/regions/      AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/countries_*.csv'     @SALES_DEV.RAW.STG_RAW_FILES/countries/    AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/locations_*.csv'     @SALES_DEV.RAW.STG_RAW_FILES/locations/    AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/departments_*.csv'   @SALES_DEV.RAW.STG_RAW_FILES/departments/  AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/jobs_*.csv'          @SALES_DEV.RAW.STG_RAW_FILES/jobs/         AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/job_history_*.csv'   @SALES_DEV.RAW.STG_RAW_FILES/job_history/  AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/employees_*.csv'     @SALES_DEV.RAW.STG_RAW_FILES/employees/    AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/users_*.parquet'     @SALES_DEV.RAW.STG_RAW_FILES/users/        AUTO_COMPRESS = FALSE OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/products_*.parquet'  @SALES_DEV.RAW.STG_RAW_FILES/products/     AUTO_COMPRESS = FALSE OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/orders_*.parquet'    @SALES_DEV.RAW.STG_RAW_FILES/orders/       AUTO_COMPRESS = FALSE OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/reviews_*.parquet'   @SALES_DEV.RAW.STG_RAW_FILES/reviews/      AUTO_COMPRESS = FALSE OVERWRITE = TRUE;
-- PUT 'file://C:/snowflake_files/daily/20261105/family_*.json'       @SALES_DEV.RAW.STG_RAW_FILES/family/       AUTO_COMPRESS = TRUE  OVERWRITE = TRUE;

/* ---------------------------------------------------------------------------
   4. VERIFY + PREVIEW BEFORE LOADING
   --------------------------------------------------------------------------- */

LIST @SALES_DEV.RAW.STG_RAW_FILES;        -- 12 files at the top level (routed into folders in Script 05)

-- Preview a CSV
SELECT $1, $2, $3, $4, $5, $6, METADATA$FILENAME
FROM @SALES_DEV.RAW.STG_RAW_FILES
     (FILE_FORMAT => 'SALES_DEV.RAW.FF_CSV', PATTERN => '.*(locations|LOCATIONS)_[0-9]{8}_[0-9]{6}[.].*')
LIMIT 10;

-- Preview a Parquet file
SELECT $1, METADATA$FILENAME
FROM @SALES_DEV.RAW.STG_RAW_FILES
     (FILE_FORMAT => 'SALES_DEV.RAW.FF_PARQUET', PATTERN => '.*(orders|ORDERS)_[0-9]{8}_[0-9]{6}[.].*')
LIMIT 5;

-- Preview the JSON
SELECT $1, METADATA$FILENAME
FROM @SALES_DEV.RAW.STG_RAW_FILES
     (FILE_FORMAT => 'SALES_DEV.RAW.FF_JSON', PATTERN => '.*(family|FAMILY)_[0-9]{8}_[0-9]{6}[.].*');

-- Column names and types read straight from a Parquet file
SELECT *
FROM TABLE(INFER_SCHEMA(
        LOCATION    => '@SALES_DEV.RAW.STG_RAW_FILES',
        FILE_FORMAT => 'SALES_DEV.RAW.FF_PARQUET'));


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


/* =============================================================================
   Script 05 : Day 1 - load, verify, validate, archive
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   ============================================================================= */

-- Route: move the files uploaded to the stage root into their table folders
CALL SALES_DEV.RAW.SP_ROUTE_LANDING_FILES();      -- 12 entries under "moved"
LIST @SALES_DEV.RAW.STG_RAW_FILES;                -- e.g. stg_raw_files/orders/orders_20261105_060000.parquet

-- Load: every table is filled from its latest (= Day 1) file
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();

-- This run's audit rows: SUCCESS for all 12, FILE_NAME = the Day 1 file
SELECT LOAD_DATE, FILE_DATE, TABLE_NAME, LOAD_TYPE, STATUS, FILE_NAME, ROWS_LOADED, ERRORS_SEEN, ERROR_MESSAGE
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
WHERE  RUN_ID = (SELECT RUN_ID FROM SALES_DEV.AUDIT.LOAD_AUDIT ORDER BY START_TS DESC LIMIT 1)
ORDER  BY TABLE_NAME;

-- Row counts per table (must match the Day 1 files)
SELECT 'REGIONS'     AS TBL, COUNT(*) AS CNT FROM SALES_DEV.RAW.REGIONS     UNION ALL
SELECT 'COUNTRIES',          COUNT(*)        FROM SALES_DEV.RAW.COUNTRIES   UNION ALL
SELECT 'LOCATIONS',          COUNT(*)        FROM SALES_DEV.RAW.LOCATIONS   UNION ALL
SELECT 'DEPARTMENTS',        COUNT(*)        FROM SALES_DEV.RAW.DEPARTMENTS UNION ALL
SELECT 'JOBS',               COUNT(*)        FROM SALES_DEV.RAW.JOBS        UNION ALL
SELECT 'JOB_HISTORY',        COUNT(*)        FROM SALES_DEV.RAW.JOB_HISTORY UNION ALL
SELECT 'EMPLOYEES',          COUNT(*)        FROM SALES_DEV.RAW.EMPLOYEES   UNION ALL
SELECT 'USERS',              COUNT(*)        FROM SALES_DEV.RAW.USERS       UNION ALL
SELECT 'PRODUCTS',           COUNT(*)        FROM SALES_DEV.RAW.PRODUCTS    UNION ALL
SELECT 'ORDERS',             COUNT(*)        FROM SALES_DEV.RAW.ORDERS      UNION ALL
SELECT 'REVIEWS',            COUNT(*)        FROM SALES_DEV.RAW.REVIEWS     UNION ALL
SELECT 'FAMILY_RAW',         COUNT(*)        FROM SALES_DEV.RAW.FAMILY_RAW
ORDER BY 1;

-- Lineage: every row knows its file and load time
SELECT SRC_FILE_NAME, MIN(LOAD_TS) AS LOADED_AT, COUNT(*) AS ROWS_IN_FILE
FROM   SALES_DEV.RAW.ORDERS
GROUP  BY SRC_FILE_NAME;

-- JSON read as rows through the helper views
SELECT * FROM SALES_DEV.RAW.V_FAMILY_CHILDREN;
SELECT * FROM SALES_DEV.RAW.V_FAMILY_CITIES ORDER BY CITY_NAME, YEAR_LIVED;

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

-- Re-run safety: every table already holds its file (now archived) -> NO_NEW_FILES
CALL SALES_DEV.RAW.SP_LOAD_RAW_FILES();
SELECT LOAD_DATE, FILE_DATE, TABLE_NAME, LOAD_TYPE, STATUS, FILE_NAME, ROWS_LOADED, ERRORS_SEEN, ERROR_MESSAGE
FROM   SALES_DEV.AUDIT.LOAD_AUDIT
WHERE  RUN_ID = (SELECT RUN_ID FROM SALES_DEV.AUDIT.LOAD_AUDIT ORDER BY START_TS DESC LIMIT 1)
ORDER  BY TABLE_NAME;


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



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

PUT 'file:///mnt/d/Downloads/load_framework_truncate_load_stage_folders/data/daily/20261105/?*'
    @SALES_DEV.RAW.STG_RAW_FILES/
    AUTO_COMPRESS = TRUE OVERWRITE = TRUE PARALLEL = 8;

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

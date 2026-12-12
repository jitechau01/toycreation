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

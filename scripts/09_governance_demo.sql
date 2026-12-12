/* =============================================================================
   Script 09 : Data governance demo on the RAW layer
               classification -> tagging -> column masking -> row access
   Prepared By: Jitendra Chauhan  |  Connect: +918368258062, jitechau01@gmail.com
   -----------------------------------------------------------------------------
   Runs on the tables loaded by Scripts 01-06 (Day 1 + Day 2 loaded).
   Needs Enterprise Edition or higher (a Snowflake trial account is Enterprise
   unless you chose otherwise) and ACCOUNTADMIN for the setup.

   Objects created
     SALES_DEV.GOVERNANCE                      schema for tags, policies, mapping table
     Tags         PII_TYPE, DATA_DOMAIN, DATA_OWNER, SENSITIVITY
     Masking      MP_PII_STRING, MP_PII_NUMBER, MP_PII_DATE  (attached to tag PII_TYPE)
     Row access   RAP_BY_DEPARTMENT + DEPT_ACCESS_MAP        (EMPLOYEES, JOB_HISTORY)
     Demo roles   GOV_PII_FULL, GOV_ANALYST, GOV_SALES_MGR, GOV_IT_MGR

   Run it once top to bottom. To start again, run section 7 (reset) first.
   Note: re-running Script 01 recreates the RAW tables and drops their tags
   and policies - run this script again afterwards.
   ============================================================================= */

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE COMPUTE_WH;

/* ---------------------------------------------------------------------------
   1. SETUP: governance schema + demo roles
   --------------------------------------------------------------------------- */

CREATE SCHEMA IF NOT EXISTS SALES_DEV.GOVERNANCE
    COMMENT = 'Tags, masking policies, row access policies and their mapping tables';

CREATE ROLE IF NOT EXISTS GOV_PII_FULL  COMMENT = 'Demo: sees PII unmasked, all departments';
CREATE ROLE IF NOT EXISTS GOV_ANALYST   COMMENT = 'Demo: PII masked, all departments';
CREATE ROLE IF NOT EXISTS GOV_SALES_MGR COMMENT = 'Demo: PII masked, only Sales (department 80)';
CREATE ROLE IF NOT EXISTS GOV_IT_MGR    COMMENT = 'Demo: PII masked, only IT (department 60)';

-- Read access for the 4 demo roles, and grant them to you
EXECUTE IMMEDIATE $$
DECLARE
    roles ARRAY   DEFAULT ARRAY_CONSTRUCT('GOV_PII_FULL', 'GOV_ANALYST', 'GOV_SALES_MGR', 'GOV_IT_MGR');
    n     INTEGER DEFAULT 3;
    r     VARCHAR;
    s     VARCHAR;
BEGIN
    FOR i IN 0 TO n DO
        r := GET(roles, i)::VARCHAR;
        s := 'GRANT USAGE ON WAREHOUSE COMPUTE_WH TO ROLE ' || r;              EXECUTE IMMEDIATE :s;
        s := 'GRANT USAGE ON DATABASE SALES_DEV TO ROLE ' || r;                EXECUTE IMMEDIATE :s;
        s := 'GRANT USAGE ON SCHEMA SALES_DEV.RAW TO ROLE ' || r;              EXECUTE IMMEDIATE :s;
        s := 'GRANT SELECT ON ALL TABLES IN SCHEMA SALES_DEV.RAW TO ROLE ' || r; EXECUTE IMMEDIATE :s;
        s := 'GRANT SELECT ON ALL VIEWS IN SCHEMA SALES_DEV.RAW TO ROLE ' || r;  EXECUTE IMMEDIATE :s;
        s := 'GRANT ROLE ' || r || ' TO USER "' || CURRENT_USER() || '"';             EXECUTE IMMEDIATE :s;
    END FOR;
    RETURN 'grants done for 4 roles';
END;
$$;

/* ---------------------------------------------------------------------------
   2. CLASSIFICATION: let Snowflake find the sensitive columns
      SYSTEM$CLASSIFY samples the data and recommends two system tags per
      column: SNOWFLAKE.CORE.SEMANTIC_CATEGORY (NAME, EMAIL, PHONE_NUMBER,
      DATE_OF_BIRTH, ...) and SNOWFLAKE.CORE.PRIVACY_CATEGORY (IDENTIFIER,
      QUASI_IDENTIFIER, SENSITIVE). auto_tag = true sets them on the columns.
      Run BEFORE masking: classification must see the real values.
   --------------------------------------------------------------------------- */

CALL SYSTEM$CLASSIFY('SALES_DEV.RAW.USERS',     {'auto_tag': true});
CALL SYSTEM$CLASSIFY('SALES_DEV.RAW.EMPLOYEES', {'auto_tag': true});
CALL SYSTEM$CLASSIFY('SALES_DEV.RAW.LOCATIONS', {'auto_tag': true});

-- Whole schema in one call (classifies every table in RAW):
-- CALL SYSTEM$CLASSIFY_SCHEMA('SALES_DEV.RAW', {'auto_tag': true});

-- What did classification find? (system tags live in the SNOWFLAKE database)
SELECT OBJECT_NAME AS TABLE_NAME, COLUMN_NAME, TAG_NAME, TAG_VALUE
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('SALES_DEV.RAW.USERS', 'table'))
WHERE  TAG_DATABASE = 'SNOWFLAKE'
UNION ALL
SELECT OBJECT_NAME, COLUMN_NAME, TAG_NAME, TAG_VALUE
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('SALES_DEV.RAW.EMPLOYEES', 'table'))
WHERE  TAG_DATABASE = 'SNOWFLAKE'
UNION ALL
SELECT OBJECT_NAME, COLUMN_NAME, TAG_NAME, TAG_VALUE
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('SALES_DEV.RAW.LOCATIONS', 'table'))
WHERE  TAG_DATABASE = 'SNOWFLAKE'
ORDER  BY 1, 2, 3;

-- Optional - automatic classification: a profile on the schema re-classifies
-- new and changed tables on its own (check the current syntax in the docs).
-- CREATE OR REPLACE SNOWFLAKE.DATA_PRIVACY.CLASSIFICATION_PROFILE SALES_DEV.GOVERNANCE.CP_RAW(
--     {'minimum_object_age_for_classification_days': 0,
--      'maximum_classification_validity_days': 30,
--      'auto_tag': true});
-- ALTER SCHEMA SALES_DEV.RAW SET CLASSIFICATION_PROFILE = 'SALES_DEV.GOVERNANCE.CP_RAW';

/* ---------------------------------------------------------------------------
   3. TAGGING: our own tags on schemas, tables and columns
      Object tags describe the data (domain, owner, sensitivity).
      The column tag PII_TYPE also drives masking (section 4).
   --------------------------------------------------------------------------- */

CREATE TAG IF NOT EXISTS SALES_DEV.GOVERNANCE.PII_TYPE
    ALLOWED_VALUES 'NAME', 'EMAIL', 'PHONE', 'ADDRESS', 'DOB', 'SALARY'
    COMMENT = 'Kind of personal data in a column; masking policies are attached to this tag';

CREATE TAG IF NOT EXISTS SALES_DEV.GOVERNANCE.DATA_DOMAIN
    ALLOWED_VALUES 'HR', 'SALES', 'REFERENCE'
    COMMENT = 'Business domain of a table';

CREATE TAG IF NOT EXISTS SALES_DEV.GOVERNANCE.DATA_OWNER
    COMMENT = 'Business owner of a table';

CREATE TAG IF NOT EXISTS SALES_DEV.GOVERNANCE.SENSITIVITY
    ALLOWED_VALUES 'PUBLIC', 'INTERNAL', 'CONFIDENTIAL', 'RESTRICTED'
    COMMENT = 'Sensitivity level; set on the schema and overridden per table';

-- Schema level: every table in RAW inherits SENSITIVITY = INTERNAL
ALTER SCHEMA SALES_DEV.RAW SET TAG SALES_DEV.GOVERNANCE.SENSITIVITY = 'INTERNAL';

-- Table level (overrides the inherited value where set)
ALTER TABLE SALES_DEV.RAW.EMPLOYEES   SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'HR',
                                              SALES_DEV.GOVERNANCE.DATA_OWNER  = 'HR Operations',
                                              SALES_DEV.GOVERNANCE.SENSITIVITY = 'CONFIDENTIAL';
ALTER TABLE SALES_DEV.RAW.JOB_HISTORY SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'HR',
                                              SALES_DEV.GOVERNANCE.DATA_OWNER  = 'HR Operations';
ALTER TABLE SALES_DEV.RAW.USERS       SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'SALES',
                                              SALES_DEV.GOVERNANCE.DATA_OWNER  = 'E-commerce',
                                              SALES_DEV.GOVERNANCE.SENSITIVITY = 'CONFIDENTIAL';
ALTER TABLE SALES_DEV.RAW.ORDERS      SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'SALES',
                                              SALES_DEV.GOVERNANCE.DATA_OWNER  = 'E-commerce';
ALTER TABLE SALES_DEV.RAW.PRODUCTS    SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'SALES',
                                              SALES_DEV.GOVERNANCE.DATA_OWNER  = 'E-commerce';
ALTER TABLE SALES_DEV.RAW.REVIEWS     SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'SALES',
                                              SALES_DEV.GOVERNANCE.DATA_OWNER  = 'E-commerce';
ALTER TABLE SALES_DEV.RAW.REGIONS     SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'REFERENCE';
ALTER TABLE SALES_DEV.RAW.COUNTRIES   SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'REFERENCE';
ALTER TABLE SALES_DEV.RAW.LOCATIONS   SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'REFERENCE';
ALTER TABLE SALES_DEV.RAW.DEPARTMENTS SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'REFERENCE';
ALTER TABLE SALES_DEV.RAW.JOBS        SET TAG SALES_DEV.GOVERNANCE.DATA_DOMAIN = 'REFERENCE';

-- Column level: which columns hold personal data (guided by the classification result)
ALTER TABLE SALES_DEV.RAW.EMPLOYEES MODIFY
    COLUMN FIRST_NAME     SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'NAME',
    COLUMN LAST_NAME      SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'NAME',
    COLUMN EMAIL          SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'EMAIL',
    COLUMN PHONE_NUMBER   SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'PHONE',
    COLUMN SALARY         SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'SALARY';

ALTER TABLE SALES_DEV.RAW.USERS MODIFY
    COLUMN NAME           SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'NAME',
    COLUMN EMAIL          SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'EMAIL',
    COLUMN BIRTH_DATE     SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'DOB';

ALTER TABLE SALES_DEV.RAW.LOCATIONS MODIFY
    COLUMN STREET_ADDRESS SET TAG SALES_DEV.GOVERNANCE.PII_TYPE = 'ADDRESS';

-- Read the tags back
-- a) one tag on one object
SELECT SYSTEM$GET_TAG('SALES_DEV.GOVERNANCE.DATA_DOMAIN', 'SALES_DEV.RAW.EMPLOYEES', 'table') AS DATA_DOMAIN;

-- b) all tags on a table, including the SENSITIVITY it inherits from the schema
SELECT TAG_NAME, TAG_VALUE, LEVEL
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.TAG_REFERENCES('SALES_DEV.RAW.ORDERS', 'table'));

-- c) all column tags on a table (ours + the classification system tags)
SELECT COLUMN_NAME, TAG_DATABASE || '.' || TAG_SCHEMA || '.' || TAG_NAME AS TAG, TAG_VALUE
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.TAG_REFERENCES_ALL_COLUMNS('SALES_DEV.RAW.EMPLOYEES', 'table'))
ORDER  BY COLUMN_NAME, TAG;

-- d) account-wide inventory: every PII column in the account (ACCOUNT_USAGE lags up to ~2 hours)
SELECT OBJECT_DATABASE, OBJECT_SCHEMA, OBJECT_NAME, COLUMN_NAME, TAG_VALUE AS PII_TYPE
FROM   SNOWFLAKE.ACCOUNT_USAGE.TAG_REFERENCES
WHERE  TAG_NAME = 'PII_TYPE' AND DOMAIN = 'COLUMN' AND OBJECT_DELETED IS NULL
ORDER  BY OBJECT_NAME, COLUMN_NAME;

/* ---------------------------------------------------------------------------
   4. COLUMN MASKING: tag-based masking policies
      One policy per data type, attached to the PII_TYPE tag. Every column that
      carries the tag is masked automatically - including columns tagged later.
      The string policy masks differently per tag value (EMAIL, PHONE, NAME ...).
      Only GOV_PII_FULL sees real values; everyone else (ACCOUNTADMIN too) sees masked.
   --------------------------------------------------------------------------- */

CREATE MASKING POLICY IF NOT EXISTS SALES_DEV.GOVERNANCE.MP_PII_STRING
    AS (val STRING) RETURNS STRING ->
    CASE
        WHEN CURRENT_ROLE() IN ('GOV_PII_FULL') THEN val
        WHEN val IS NULL THEN NULL
        WHEN SYSTEM$GET_TAG_ON_CURRENT_COLUMN('SALES_DEV.GOVERNANCE.PII_TYPE') = 'EMAIL'
             THEN IFF(CONTAINS(val, '@'), REGEXP_REPLACE(val, '^[^@]+', '*****'), '*****')   -- *****@gmail.com
        WHEN SYSTEM$GET_TAG_ON_CURRENT_COLUMN('SALES_DEV.GOVERNANCE.PII_TYPE') = 'PHONE'
             THEN '***-***-' || RIGHT(REGEXP_REPLACE(val, '[^0-9]', ''), 4)                  -- ***-***-4567
        WHEN SYSTEM$GET_TAG_ON_CURRENT_COLUMN('SALES_DEV.GOVERNANCE.PII_TYPE') = 'NAME'
             THEN LEFT(val, 1) || '*****'                                                   -- R*****
        ELSE '*****'                                                                        -- ADDRESS and anything else
    END
    COMMENT = 'Masks PII strings by PII_TYPE tag value; GOV_PII_FULL sees clear text';

CREATE MASKING POLICY IF NOT EXISTS SALES_DEV.GOVERNANCE.MP_PII_NUMBER
    AS (val NUMBER(10,2)) RETURNS NUMBER(10,2) ->
    CASE
        WHEN CURRENT_ROLE() IN ('GOV_PII_FULL') THEN val
        ELSE FLOOR(val / 5000) * 5000                                                       -- salary band: 17000 -> 15000
    END
    COMMENT = 'Shows salary as a 5000 band unless GOV_PII_FULL';

CREATE MASKING POLICY IF NOT EXISTS SALES_DEV.GOVERNANCE.MP_PII_DATE
    AS (val DATE) RETURNS DATE ->
    CASE
        WHEN CURRENT_ROLE() IN ('GOV_PII_FULL') THEN val
        ELSE DATE_FROM_PARTS(YEAR(val), 1, 1)                                               -- keep the year only
    END
    COMMENT = 'Keeps only the year of a date of birth unless GOV_PII_FULL';

-- Attach all three to the tag (one policy per data type)
ALTER TAG SALES_DEV.GOVERNANCE.PII_TYPE SET
    MASKING POLICY SALES_DEV.GOVERNANCE.MP_PII_STRING,
    MASKING POLICY SALES_DEV.GOVERNANCE.MP_PII_NUMBER,
    MASKING POLICY SALES_DEV.GOVERNANCE.MP_PII_DATE;

/* ---------------------------------------------------------------------------
   5. ROW ACCESS: each role sees only its departments
      A mapping table says which role sees which department (-1 = all).
      The same policy protects EMPLOYEES and JOB_HISTORY.
      ACCOUNTADMIN is mapped to all departments: the load framework runs as
      ACCOUNTADMIN, and truncate & load DELETEs only the rows it can see.
   --------------------------------------------------------------------------- */

CREATE OR REPLACE TABLE SALES_DEV.GOVERNANCE.DEPT_ACCESS_MAP (
    ROLE_NAME      VARCHAR(100),
    DEPARTMENT_ID  NUMBER(4,0)       -- -1 = every department
);

INSERT INTO SALES_DEV.GOVERNANCE.DEPT_ACCESS_MAP VALUES
    ('ACCOUNTADMIN',  -1),
    ('GOV_PII_FULL',  -1),
    ('GOV_ANALYST',   -1),
    ('GOV_SALES_MGR', 80),
    ('GOV_IT_MGR',    60),
    ('GOV_IT_MGR',    280);           -- IT manager also sees Data Engineering (Day 2)

CREATE ROW ACCESS POLICY IF NOT EXISTS SALES_DEV.GOVERNANCE.RAP_BY_DEPARTMENT
    AS (dept_id NUMBER) RETURNS BOOLEAN ->
    EXISTS (
        SELECT 1
        FROM   SALES_DEV.GOVERNANCE.DEPT_ACCESS_MAP m
        WHERE  m.ROLE_NAME = CURRENT_ROLE()
          AND  (m.DEPARTMENT_ID = -1 OR m.DEPARTMENT_ID = dept_id)
    )
    COMMENT = 'Row filter by department, driven by DEPT_ACCESS_MAP';

ALTER TABLE SALES_DEV.RAW.EMPLOYEES   ADD ROW ACCESS POLICY SALES_DEV.GOVERNANCE.RAP_BY_DEPARTMENT ON (DEPARTMENT_ID);
ALTER TABLE SALES_DEV.RAW.JOB_HISTORY ADD ROW ACCESS POLICY SALES_DEV.GOVERNANCE.RAP_BY_DEPARTMENT ON (DEPARTMENT_ID);

-- Which policies protect a table?
SELECT POLICY_NAME, POLICY_KIND, REF_COLUMN_NAME, TAG_NAME, POLICY_STATUS
FROM   TABLE(SALES_DEV.INFORMATION_SCHEMA.POLICY_REFERENCES(
           REF_ENTITY_NAME => 'SALES_DEV.RAW.EMPLOYEES', REF_ENTITY_DOMAIN => 'table'));

/* ---------------------------------------------------------------------------
   6. SEE IT WORK: same queries, four roles
      USE SECONDARY ROLES NONE: Snowsight activates ALL your roles as secondary
      roles by default. The policies check CURRENT_ROLE(), and turning secondary
      roles off makes each test show exactly one role's view.
   --------------------------------------------------------------------------- */

USE SECONDARY ROLES NONE;

-- 6a. GOV_PII_FULL: everything in clear text, all employees (33 after Day 2)
USE ROLE GOV_PII_FULL;
SELECT EMPLOYEE_ID, FIRST_NAME, LAST_NAME, EMAIL, PHONE_NUMBER, SALARY, DEPARTMENT_ID
FROM   SALES_DEV.RAW.EMPLOYEES ORDER BY EMPLOYEE_ID LIMIT 10;
SELECT ID, NAME, EMAIL, BIRTH_DATE FROM SALES_DEV.RAW.USERS ORDER BY ID LIMIT 5;
SELECT COUNT(*) AS EMPLOYEES_VISIBLE FROM SALES_DEV.RAW.EMPLOYEES;

-- 6b. GOV_ANALYST: all rows, PII masked (names R*****, *****@gmail.com, salary bands, birth year only)
USE ROLE GOV_ANALYST;
SELECT EMPLOYEE_ID, FIRST_NAME, LAST_NAME, EMAIL, PHONE_NUMBER, SALARY, DEPARTMENT_ID
FROM   SALES_DEV.RAW.EMPLOYEES ORDER BY EMPLOYEE_ID LIMIT 10;
SELECT ID, NAME, EMAIL, BIRTH_DATE FROM SALES_DEV.RAW.USERS ORDER BY ID LIMIT 5;
SELECT LOCATION_ID, STREET_ADDRESS, CITY FROM SALES_DEV.RAW.LOCATIONS LIMIT 5;
SELECT COUNT(*) AS EMPLOYEES_VISIBLE FROM SALES_DEV.RAW.EMPLOYEES;

-- 6c. GOV_SALES_MGR: masked, and only department 80 (5 employees after Day 2)
USE ROLE GOV_SALES_MGR;
SELECT EMPLOYEE_ID, FIRST_NAME, EMAIL, SALARY, DEPARTMENT_ID FROM SALES_DEV.RAW.EMPLOYEES ORDER BY EMPLOYEE_ID;
SELECT DEPARTMENT_ID, COUNT(*) FROM SALES_DEV.RAW.JOB_HISTORY GROUP BY 1;

-- 6d. GOV_IT_MGR: masked, departments 60 and 280 (5 employees after Day 2)
USE ROLE GOV_IT_MGR;
SELECT EMPLOYEE_ID, FIRST_NAME, EMAIL, SALARY, DEPARTMENT_ID FROM SALES_DEV.RAW.EMPLOYEES ORDER BY EMPLOYEE_ID;

-- 6e. Row counts side by side (run each line under its role, or compare the results above)
--     After Day 2: GOV_PII_FULL 33 | GOV_ANALYST 33 | GOV_SALES_MGR 5 | GOV_IT_MGR 5

-- 6f. ACCOUNTADMIN: all rows (mapped to -1) but PII still MASKED - the owner is not exempt
USE ROLE ACCOUNTADMIN;
SELECT EMPLOYEE_ID, FIRST_NAME, EMAIL, SALARY FROM SALES_DEV.RAW.EMPLOYEES ORDER BY EMPLOYEE_ID LIMIT 5;

-- 6g. Give a role access without touching any policy: just change the mapping
INSERT INTO SALES_DEV.GOVERNANCE.DEPT_ACCESS_MAP VALUES ('GOV_SALES_MGR', 20);   -- Sales manager now also sees Marketing (+2 rows)
USE ROLE GOV_SALES_MGR;
SELECT DEPARTMENT_ID, COUNT(*) FROM SALES_DEV.RAW.EMPLOYEES GROUP BY 1 ORDER BY 1;
USE ROLE ACCOUNTADMIN;

USE SECONDARY ROLES ALL;   -- back to the Snowsight default

/* ---------------------------------------------------------------------------
   7. RESET (run before re-running this script, or to remove the demo)
      Policies must be detached before they (or their schema) can be dropped.
   --------------------------------------------------------------------------- */

-- USE ROLE ACCOUNTADMIN;
-- ALTER TABLE SALES_DEV.RAW.EMPLOYEES   DROP ROW ACCESS POLICY SALES_DEV.GOVERNANCE.RAP_BY_DEPARTMENT;
-- ALTER TABLE SALES_DEV.RAW.JOB_HISTORY DROP ROW ACCESS POLICY SALES_DEV.GOVERNANCE.RAP_BY_DEPARTMENT;
-- ALTER TAG SALES_DEV.GOVERNANCE.PII_TYPE UNSET
--     MASKING POLICY SALES_DEV.GOVERNANCE.MP_PII_STRING,
--     MASKING POLICY SALES_DEV.GOVERNANCE.MP_PII_NUMBER,
--     MASKING POLICY SALES_DEV.GOVERNANCE.MP_PII_DATE;
-- ALTER SCHEMA SALES_DEV.RAW UNSET TAG SALES_DEV.GOVERNANCE.SENSITIVITY;
-- DROP SCHEMA IF EXISTS SALES_DEV.GOVERNANCE CASCADE;     -- tags, policies, mapping table
-- DROP ROLE IF EXISTS GOV_PII_FULL;
-- DROP ROLE IF EXISTS GOV_ANALYST;
-- DROP ROLE IF EXISTS GOV_SALES_MGR;
-- DROP ROLE IF EXISTS GOV_IT_MGR;

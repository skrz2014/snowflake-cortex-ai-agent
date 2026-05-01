-- ============================================================================
-- DEPLOY ALL — Production-Grade AI Agent with Governance on Snowflake
-- ============================================================================
-- Run as: SYSADMIN (switch to SECURITYADMIN where noted)
--
-- EXECUTION ORDER: Run sections sequentially.
-- ⏳ After Phase 3, wait ~2 minutes for Cortex Search index before continuing.
--
-- TIP: Run phase files individually for first-time setup so you can
--      inspect results and catch any region-specific GA gaps.
-- ============================================================================

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 1: Foundation — database, warehouse, RBAC
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE DATABASE AI_AGENT_DB;
CREATE SCHEMA AI_AGENT_DB.RAW;
CREATE SCHEMA AI_AGENT_DB.CURATED;
CREATE SCHEMA AI_AGENT_DB.AGENT;
CREATE SCHEMA AI_AGENT_DB.AUDIT;
CREATE SCHEMA AI_AGENT_DB.GOVERNANCE;

CREATE OR REPLACE WAREHOUSE AGENT_WH
  WAREHOUSE_SIZE = 'SMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE
  COMMENT = 'Dedicated warehouse for AI agent workloads';

CREATE ROLE IF NOT EXISTS AGENT_ADMIN;
CREATE ROLE IF NOT EXISTS AGENT_EXECUTOR;
CREATE ROLE IF NOT EXISTS AGENT_AUDITOR;
CREATE ROLE IF NOT EXISTS AGENT_USER;

GRANT ROLE AGENT_EXECUTOR TO ROLE AGENT_ADMIN;
GRANT ROLE AGENT_USER     TO ROLE AGENT_ADMIN;
GRANT ROLE AGENT_ADMIN    TO ROLE SYSADMIN;
GRANT ROLE AGENT_AUDITOR  TO ROLE SECURITYADMIN;

GRANT USAGE ON DATABASE AI_AGENT_DB                          TO ROLE AGENT_EXECUTOR;
GRANT USAGE ON SCHEMA   AI_AGENT_DB.CURATED                  TO ROLE AGENT_EXECUTOR;
GRANT USAGE ON SCHEMA   AI_AGENT_DB.AGENT                    TO ROLE AGENT_EXECUTOR;
GRANT SELECT ON ALL     TABLES IN SCHEMA AI_AGENT_DB.CURATED TO ROLE AGENT_EXECUTOR;
GRANT SELECT ON FUTURE  TABLES IN SCHEMA AI_AGENT_DB.CURATED TO ROLE AGENT_EXECUTOR;
GRANT USAGE ON WAREHOUSE AGENT_WH                            TO ROLE AGENT_EXECUTOR;

GRANT USAGE  ON DATABASE AI_AGENT_DB                         TO ROLE AGENT_AUDITOR;
GRANT USAGE  ON SCHEMA   AI_AGENT_DB.AUDIT                   TO ROLE AGENT_AUDITOR;
GRANT SELECT ON ALL      TABLES IN SCHEMA AI_AGENT_DB.AUDIT  TO ROLE AGENT_AUDITOR;
GRANT SELECT ON FUTURE   TABLES IN SCHEMA AI_AGENT_DB.AUDIT  TO ROLE AGENT_AUDITOR;

GRANT ALL ON DATABASE   AI_AGENT_DB                          TO ROLE AGENT_ADMIN;
GRANT ALL ON ALL SCHEMAS IN DATABASE AI_AGENT_DB             TO ROLE AGENT_ADMIN;
GRANT USAGE ON WAREHOUSE AGENT_WH                            TO ROLE AGENT_ADMIN;

GRANT USAGE ON DATABASE  AI_AGENT_DB                         TO ROLE AGENT_USER;
GRANT USAGE ON SCHEMA    AI_AGENT_DB.AGENT                   TO ROLE AGENT_USER;
GRANT USAGE ON WAREHOUSE AGENT_WH                            TO ROLE AGENT_USER;

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 2: Data layer
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE TABLE AI_AGENT_DB.CURATED.PRODUCTS (
    PRODUCT_ID   NUMBER AUTOINCREMENT,
    PRODUCT_NAME VARCHAR(200),
    CATEGORY     VARCHAR(100),
    PRICE        NUMBER(10,2),
    REGION       VARCHAR(50),
    LAUNCH_DATE  DATE,
    STATUS       VARCHAR(20) DEFAULT 'ACTIVE',
    CREATED_AT   TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE AI_AGENT_DB.CURATED.SALES (
    SALE_ID          NUMBER AUTOINCREMENT,
    PRODUCT_ID       NUMBER,
    CUSTOMER_SEGMENT VARCHAR(50),
    REGION           VARCHAR(50),
    SALE_DATE        DATE,
    QUANTITY         NUMBER,
    REVENUE          NUMBER(12,2),
    CREATED_AT       TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE AI_AGENT_DB.CURATED.KNOWLEDGE_BASE (
    DOC_ID       NUMBER AUTOINCREMENT,
    TITLE        VARCHAR(500),
    CONTENT      VARCHAR(16777216),
    CATEGORY     VARCHAR(100),
    SOURCE       VARCHAR(200),
    AUTHOR       VARCHAR(100),
    CREATED_DATE DATE,
    LAST_UPDATED TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

INSERT INTO AI_AGENT_DB.CURATED.PRODUCTS
    (PRODUCT_NAME, CATEGORY, PRICE, REGION, LAUNCH_DATE)
VALUES
    ('DataVault Pro',  'Storage',          299.99, 'North America', '2024-01-15'),
    ('QueryEngine X',  'Analytics',        499.99, 'EMEA',          '2024-03-01'),
    ('StreamFlow',     'Data Engineering', 199.99, 'APAC',          '2024-06-10'),
    ('SecureConnect',  'Security',         399.99, 'North America', '2024-02-20'),
    ('AI Insights',    'AI/ML',            699.99, 'Global',        '2024-09-01');

INSERT INTO AI_AGENT_DB.CURATED.SALES
    (PRODUCT_ID, CUSTOMER_SEGMENT, REGION, SALE_DATE, QUANTITY, REVENUE)
SELECT
    UNIFORM(1, 5, RANDOM()),
    CASE UNIFORM(1,3,RANDOM()) WHEN 1 THEN 'Enterprise' WHEN 2 THEN 'Mid-Market' ELSE 'SMB' END,
    CASE UNIFORM(1,4,RANDOM()) WHEN 1 THEN 'North America' WHEN 2 THEN 'EMEA' WHEN 3 THEN 'APAC' ELSE 'LATAM' END,
    DATEADD(DAY, -UNIFORM(1,365,RANDOM()), CURRENT_DATE()),
    UNIFORM(1, 50, RANDOM()),
    UNIFORM(1000, 50000, RANDOM())
FROM TABLE(GENERATOR(ROWCOUNT => 500));

INSERT INTO AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
    (TITLE, CONTENT, CATEGORY, SOURCE, AUTHOR, CREATED_DATE)
VALUES
    ('Agent Identity Best Practices',
     'AI agents in production must have verifiable identities. Key principles: '
     '1) Identity at creation - define rights before execution. '
     '2) Scoped access with expiration. '
     '3) Governance on outputs, not just inputs. '
     '4) Lifecycle tracking that outlasts the agent. '
     '5) Human oversight as periodic audit.',
     'Governance', 'Internal Policy', 'Security Team', '2025-01-15'),
    ('Data Access Policy for AI Agents',
     'All AI agents must operate under dedicated service roles with least-privilege access. '
     'Agents must not inherit user permissions directly. '
     'Access must be time-bounded and auditable. '
     'Derived insights from combined data sources require additional authorization.',
     'Security', 'Compliance', 'CISO Office', '2025-02-01'),
    ('Product Overview - DataVault Pro',
     'DataVault Pro is our enterprise storage solution supporting petabyte-scale workloads. '
     'Features include automatic encryption, cross-region replication, and zero-copy cloning. '
     'Ideal for regulated industries requiring SOC2 compliance.',
     'Product', 'Product Team', 'PM Team', '2024-12-01');

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 3: Cortex Search Service (RAG)
-- ⏳ Wait ~2 minutes after this block before continuing to Phase 10 validation.
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE CORTEX SEARCH SERVICE AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH
    ON CONTENT
    ATTRIBUTES CATEGORY, SOURCE
    WAREHOUSE = AGENT_WH
    TARGET_LAG = '1 hour'
AS (
    SELECT DOC_ID, TITLE, CONTENT, CATEGORY, SOURCE, AUTHOR, CREATED_DATE
    FROM AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
);

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 4: Semantic View (Cortex Analyst text-to-SQL)
-- NOTE: May not be GA in all trial regions. See docs/troubleshooting.md.
-- ──────────────────────────────────────────────────────────────────────────────
CALL SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML(
    'AI_AGENT_DB.AGENT',
    $$
name: sales_analytics
description: "Sales analytics semantic view for AI agent"
tables:
  - name: products
    description: "Product catalog"
    base_table:
      database: AI_AGENT_DB
      schema: CURATED
      table: PRODUCTS
    primary_key:
      columns:
        - PRODUCT_ID
    dimensions:
      - name: product_name
        synonyms: ["product", "item"]
        expr: PRODUCT_NAME
        data_type: VARCHAR
      - name: category
        synonyms: ["product category", "type"]
        expr: CATEGORY
        data_type: VARCHAR
        is_enum: true
      - name: region
        synonyms: ["market", "geography"]
        expr: REGION
        data_type: VARCHAR
        is_enum: true
    time_dimensions:
      - name: launch_date
        expr: LAUNCH_DATE
        data_type: DATE
    facts:
      - name: price
        expr: PRICE
        data_type: NUMBER
  - name: sales
    description: "Sales transactions"
    base_table:
      database: AI_AGENT_DB
      schema: CURATED
      table: SALES
    dimensions:
      - name: customer_segment
        synonyms: ["segment", "customer type"]
        expr: CUSTOMER_SEGMENT
        data_type: VARCHAR
        is_enum: true
      - name: sale_region
        synonyms: ["sales region", "territory"]
        expr: REGION
        data_type: VARCHAR
        is_enum: true
    time_dimensions:
      - name: sale_date
        synonyms: ["order date", "transaction date"]
        expr: SALE_DATE
        data_type: DATE
    facts:
      - name: quantity
        expr: QUANTITY
        data_type: NUMBER
      - name: revenue
        expr: REVENUE
        data_type: NUMBER
    metrics:
      - name: total_revenue
        synonyms: ["total sales", "revenue"]
        expr: SUM(REVENUE)
      - name: total_units_sold
        synonyms: ["units", "quantity sold"]
        expr: SUM(QUANTITY)
      - name: avg_order_value
        synonyms: ["AOV", "average sale"]
        expr: AVG(REVENUE)
      - name: transaction_count
        synonyms: ["number of sales", "order count"]
        expr: COUNT(*)
relationships:
  - name: sales_to_products
    left_table: sales
    right_table: products
    relationship_columns:
      - left_column: PRODUCT_ID
        right_column: PRODUCT_ID
verified_queries:
  - name: revenue_by_region
    question: "What is the total revenue by region?"
    sql: |
      SELECT REGION, SUM(REVENUE) AS TOTAL_REVENUE
      FROM AI_AGENT_DB.CURATED.SALES
      GROUP BY REGION
      ORDER BY TOTAL_REVENUE DESC
    use_as_onboarding_question: true
  - name: top_products
    question: "What are the top selling products?"
    sql: |
      SELECT p.PRODUCT_NAME, SUM(s.REVENUE) AS TOTAL_REVENUE, SUM(s.QUANTITY) AS TOTAL_UNITS
      FROM AI_AGENT_DB.CURATED.SALES s
      JOIN AI_AGENT_DB.CURATED.PRODUCTS p ON s.PRODUCT_ID = p.PRODUCT_ID
      GROUP BY p.PRODUCT_NAME
      ORDER BY TOTAL_REVENUE DESC
    use_as_onboarding_question: true
    $$
);

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 5: Audit infrastructure
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE TABLE AI_AGENT_DB.AUDIT.AGENT_REGISTRY (
    AGENT_ID               VARCHAR(100) PRIMARY KEY,
    AGENT_NAME             VARCHAR(200),
    AGENT_VERSION          VARCHAR(50),
    CREATED_BY             VARCHAR(100),
    CREATED_AT             TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    AUTHORIZED_ROLE        VARCHAR(100),
    SCOPE_DESCRIPTION      VARCHAR(1000),
    DATA_ACCESS_BOUNDARIES VARCHAR(2000),
    EXPIRATION_DATE        TIMESTAMP_NTZ,
    STATUS                 VARCHAR(20) DEFAULT 'ACTIVE'
);

CREATE OR REPLACE TABLE AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS (
    INTERACTION_ID        NUMBER AUTOINCREMENT,
    AGENT_ID              VARCHAR(100),
    SESSION_ID            VARCHAR(100),
    INVOKING_USER         VARCHAR(100),
    INVOKING_ROLE         VARCHAR(100),
    INTERACTION_TYPE      VARCHAR(50),
    INPUT_SUMMARY         VARCHAR(2000),
    OUTPUT_SUMMARY        VARCHAR(4000),
    DATA_SOURCES_ACCESSED VARIANT,
    TOKENS_USED           NUMBER,
    LATENCY_MS            NUMBER,
    STATUS                VARCHAR(20),
    ERROR_MESSAGE         VARCHAR(2000),
    CREATED_AT            TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE AI_AGENT_DB.AUDIT.DATA_ACCESS_LOG (
    LOG_ID             NUMBER AUTOINCREMENT,
    AGENT_ID           VARCHAR(100),
    SESSION_ID         VARCHAR(100),
    TABLE_ACCESSED     VARCHAR(500),
    COLUMNS_ACCESSED   VARIANT,
    ROW_COUNT_RETURNED NUMBER,
    ACCESS_TYPE        VARCHAR(50),
    PURPOSE            VARCHAR(500),
    TIMESTAMP          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE TABLE AI_AGENT_DB.AUDIT.DERIVED_OUTPUTS (
    OUTPUT_ID           NUMBER AUTOINCREMENT,
    AGENT_ID            VARCHAR(100),
    SESSION_ID          VARCHAR(100),
    SOURCE_TABLES       VARIANT,
    OUTPUT_TYPE         VARCHAR(50),
    OUTPUT_HASH         VARCHAR(64),
    OUTPUT_PREVIEW      VARCHAR(2000),
    AUTHORIZATION_SCOPE VARCHAR(500),
    FLAGGED_FOR_REVIEW  BOOLEAN DEFAULT FALSE,
    CREATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

INSERT INTO AI_AGENT_DB.AUDIT.AGENT_REGISTRY
    (AGENT_ID, AGENT_NAME, AGENT_VERSION, CREATED_BY, AUTHORIZED_ROLE,
     SCOPE_DESCRIPTION, DATA_ACCESS_BOUNDARIES, EXPIRATION_DATE)
VALUES (
    'AGENT-001',
    'Sales Intelligence Agent',
    '1.0.0',
    CURRENT_USER(),
    'AGENT_EXECUTOR',
    'Answer sales questions, provide product info, generate revenue reports',
    '{"allowed_schemas":["AI_AGENT_DB.CURATED"],"denied_columns":["SSN","CREDIT_CARD"],"max_rows":10000}',
    DATEADD(DAY, 30, CURRENT_TIMESTAMP())
);

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 6: Data governance
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY
AS (REGION VARCHAR) RETURNS BOOLEAN ->
    CASE
        WHEN CURRENT_ROLE() = 'AGENT_EXECUTOR'
            THEN REGION IN ('North America', 'EMEA', 'APAC', 'LATAM', 'Global')
        ELSE TRUE
    END;

CREATE OR REPLACE MASKING POLICY AI_AGENT_DB.GOVERNANCE.PII_MASK
AS (VAL VARCHAR) RETURNS VARCHAR ->
    CASE
        WHEN CURRENT_ROLE() IN ('AGENT_EXECUTOR', 'AGENT_USER') THEN '***MASKED***'
        ELSE VAL
    END;

CREATE OR REPLACE TAG AI_AGENT_DB.GOVERNANCE.SENSITIVITY
    ALLOWED_VALUES 'PUBLIC', 'INTERNAL', 'CONFIDENTIAL', 'RESTRICTED';
CREATE OR REPLACE TAG AI_AGENT_DB.GOVERNANCE.AGENT_ACCESSIBLE
    ALLOWED_VALUES 'YES', 'NO';

ALTER TABLE AI_AGENT_DB.CURATED.PRODUCTS
    SET TAG AI_AGENT_DB.GOVERNANCE.AGENT_ACCESSIBLE = 'YES';
ALTER TABLE AI_AGENT_DB.CURATED.SALES
    SET TAG AI_AGENT_DB.GOVERNANCE.AGENT_ACCESSIBLE = 'YES';
ALTER TABLE AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
    SET TAG AI_AGENT_DB.GOVERNANCE.SENSITIVITY = 'INTERNAL';

ALTER TABLE AI_AGENT_DB.CURATED.PRODUCTS
    ADD ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY ON (REGION);
ALTER TABLE AI_AGENT_DB.CURATED.SALES
    ADD ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY ON (REGION);
ALTER TABLE AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
    MODIFY COLUMN AUTHOR SET MASKING POLICY AI_AGENT_DB.GOVERNANCE.PII_MASK;

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 7: Cortex access
-- ──────────────────────────────────────────────────────────────────────────────
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE AGENT_EXECUTOR;

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 8: Monitoring and observability
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE VIEW AI_AGENT_DB.AUDIT.AGENT_QUERY_HISTORY AS
SELECT QUERY_ID, USER_NAME, ROLE_NAME, QUERY_TEXT, DATABASE_NAME, SCHEMA_NAME,
       EXECUTION_STATUS, TOTAL_ELAPSED_TIME, ROWS_PRODUCED, START_TIME
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE ROLE_NAME = 'AGENT_EXECUTOR'
    AND START_TIME >= DATEADD(DAY, -30, CURRENT_TIMESTAMP())
ORDER BY START_TIME DESC;

CREATE OR REPLACE VIEW AI_AGENT_DB.AUDIT.AGENT_ACCESS_HISTORY AS
SELECT QUERY_ID, QUERY_START_TIME, USER_NAME,
       DIRECT_OBJECTS_ACCESSED, BASE_OBJECTS_ACCESSED, OBJECTS_MODIFIED
FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY
WHERE QUERY_START_TIME >= DATEADD(DAY, -30, CURRENT_TIMESTAMP())
    AND USER_NAME = CURRENT_USER();

CREATE OR REPLACE ALERT AI_AGENT_DB.AUDIT.AGENT_ANOMALY_ALERT
    WAREHOUSE = AGENT_WH
    SCHEDULE = 'USING CRON 0 */6 * * * America/New_York'
    IF (EXISTS (
        SELECT 1 FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
        WHERE CREATED_AT >= DATEADD(HOUR, -6, CURRENT_TIMESTAMP())
        GROUP BY AGENT_ID HAVING COUNT(*) > 1000
    ))
    THEN
        INSERT INTO AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
            (AGENT_ID, SESSION_ID, INVOKING_USER, INTERACTION_TYPE, INPUT_SUMMARY, STATUS)
        VALUES ('SYSTEM', 'ALERT', 'SYSTEM', 'ALERT',
                'Anomalous activity: >1000 interactions in 6 hours', 'FLAGGED');

ALTER ALERT AI_AGENT_DB.AUDIT.AGENT_ANOMALY_ALERT RESUME;

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 9: Lifecycle management
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE TASK AI_AGENT_DB.GOVERNANCE.EXPIRE_AGENTS
    WAREHOUSE = AGENT_WH
    SCHEDULE = 'USING CRON 0 0 * * * America/New_York'
AS
    UPDATE AI_AGENT_DB.AUDIT.AGENT_REGISTRY
    SET STATUS = 'EXPIRED'
    WHERE EXPIRATION_DATE < CURRENT_TIMESTAMP() AND STATUS = 'ACTIVE';

ALTER TASK AI_AGENT_DB.GOVERNANCE.EXPIRE_AGENTS RESUME;

CREATE TABLE IF NOT EXISTS AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS_ARCHIVE
    LIKE AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS;

CREATE OR REPLACE TASK AI_AGENT_DB.GOVERNANCE.ARCHIVE_AUDIT_LOGS
    WAREHOUSE = AGENT_WH
    SCHEDULE = 'USING CRON 0 2 * * 0 America/New_York'
AS
BEGIN
    INSERT INTO AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS_ARCHIVE
        SELECT * FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
        WHERE CREATED_AT < DATEADD(DAY, -90, CURRENT_TIMESTAMP());
    DELETE FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
        WHERE CREATED_AT < DATEADD(DAY, -90, CURRENT_TIMESTAMP());
END;

ALTER TASK AI_AGENT_DB.GOVERNANCE.ARCHIVE_AUDIT_LOGS RESUME;

GRANT EXECUTE ALERT ON ACCOUNT TO ROLE AGENT_ADMIN;
GRANT EXECUTE TASK  ON ACCOUNT TO ROLE AGENT_ADMIN;

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 10: Validation
-- ⏳ Run these after waiting ~2 minutes from Phase 3
-- ──────────────────────────────────────────────────────────────────────────────
SELECT PARSE_JSON(
    SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
        'AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH',
        '{"query":"What are the agent identity best practices?","columns":["TITLE","CONTENT","CATEGORY"],"limit":3}'
    )
)['results'] AS SEARCH_RESULTS;

SELECT * FROM AI_AGENT_DB.AUDIT.AGENT_REGISTRY;
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.POLICY_REFERENCES
WHERE REF_DATABASE_NAME = 'AI_AGENT_DB';

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 11: Streamlit infrastructure
-- ──────────────────────────────────────────────────────────────────────────────
CREATE STAGE IF NOT EXISTS AI_AGENT_DB.AGENT.STREAMLIT_STAGE DIRECTORY = (ENABLE = TRUE);

CREATE OR REPLACE PROCEDURE AI_AGENT_DB.AGENT.UPLOAD_TO_STAGE(content STRING, stage_path STRING)
RETURNS STRING LANGUAGE PYTHON RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python') HANDLER = 'run' EXECUTE AS CALLER
AS
$$
import io
def run(session, content, stage_path):
    session.file.put_stream(io.BytesIO(content.encode('utf-8')), stage_path, auto_compress=False, overwrite=True)
    return 'Uploaded to ' + stage_path
$$;

CREATE OR REPLACE NOTIFICATION INTEGRATION AGENT_EMAIL_INTEGRATION
    TYPE = EMAIL ENABLED = TRUE
    ALLOWED_RECIPIENTS = ('your-email@example.com');  -- ← update this

CREATE OR REPLACE PROCEDURE AI_AGENT_DB.AGENT.SEND_CHAT_EMAIL(recipient STRING, subject_line STRING, body_html STRING)
RETURNS STRING LANGUAGE PYTHON RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python') HANDLER = 'run' EXECUTE AS CALLER
AS
$$
def run(session, recipient, subject_line, body_html):
    try:
        session.sql("CALL SYSTEM$SEND_EMAIL('AGENT_EMAIL_INTEGRATION', ?, ?, ?, 'text/html')",
                    params=[recipient, subject_line, body_html]).collect()
        return 'sent'
    except Exception as e:
        return 'error: ' + str(e)
$$;

CREATE OR REPLACE PROCEDURE AI_AGENT_DB.AGENT.PATCH_STREAMLIT_APP(find_str STRING, replace_str STRING)
RETURNS STRING LANGUAGE PYTHON RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python') HANDLER = 'run' EXECUTE AS CALLER
AS
$$
import io
def run(session, find_str, replace_str):
    content = session.file.get_stream('@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py').read().decode('utf-8')
    if find_str not in content:
        return 'NOT FOUND: ' + find_str[:50]
    content = content.replace(find_str, replace_str)
    session.file.put_stream(io.BytesIO(content.encode('utf-8')),
        '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py', auto_compress=False, overwrite=True)
    return 'Patched successfully'
$$;

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 14: Enhancements
-- ──────────────────────────────────────────────────────────────────────────────
CREATE OR REPLACE RESOURCE MONITOR AGENT_WH_MONITOR
    WITH CREDIT_QUOTA = 50 FREQUENCY = MONTHLY START_TIMESTAMP = IMMEDIATELY
    TRIGGERS ON 75 PERCENT DO NOTIFY ON 90 PERCENT DO SUSPEND ON 100 PERCENT DO SUSPEND_IMMEDIATE;

ALTER WAREHOUSE AGENT_WH SET RESOURCE_MONITOR = AGENT_WH_MONITOR;

CREATE ROLE IF NOT EXISTS AGENT_ANALYST;
GRANT USAGE  ON DATABASE  AI_AGENT_DB                        TO ROLE AGENT_ANALYST;
GRANT USAGE  ON SCHEMA    AI_AGENT_DB.CURATED                TO ROLE AGENT_ANALYST;
GRANT SELECT ON ALL    TABLES IN SCHEMA AI_AGENT_DB.CURATED  TO ROLE AGENT_ANALYST;
GRANT SELECT ON FUTURE TABLES IN SCHEMA AI_AGENT_DB.CURATED  TO ROLE AGENT_ANALYST;
GRANT USAGE  ON WAREHOUSE AGENT_WH                           TO ROLE AGENT_ANALYST;
GRANT ROLE AGENT_ANALYST TO ROLE SYSADMIN;

ALTER TABLE AI_AGENT_DB.AUDIT.AGENT_REGISTRY
    ADD CONSTRAINT UQ_AGENT_NAME UNIQUE (AGENT_NAME);

-- ──────────────────────────────────────────────────────────────────────────────
-- PHASE 15: Deploy Streamlit app
-- See sql/phases/15_deploy_app.sql — paste app/streamlit_app.py content there.
-- ──────────────────────────────────────────────────────────────────────────────
-- After deploying the app code via UPLOAD_TO_STAGE, run:
CREATE OR REPLACE STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP
    FROM '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE'
    MAIN_FILE = 'streamlit_app.py'
    QUERY_WAREHOUSE = AGENT_WH;

ALTER STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP ADD LIVE VERSION FROM LAST;
GRANT USAGE ON STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP TO ROLE AGENT_USER;

GRANT SELECT ON ALL    TABLES IN SCHEMA AI_AGENT_DB.AGENT TO ROLE AGENT_USER;
GRANT SELECT ON FUTURE TABLES IN SCHEMA AI_AGENT_DB.AGENT TO ROLE AGENT_USER;
GRANT SELECT ON ALL    VIEWS  IN SCHEMA AI_AGENT_DB.AGENT TO ROLE AGENT_USER;

-- ============================================================================
-- DEPLOYMENT COMPLETE
-- App:    AI_AGENT_DB.AGENT.SALES_AGENT_APP  (open in Snowsight → Streamlit)
-- Audit:  AI_AGENT_DB.AUDIT.*
-- ============================================================================

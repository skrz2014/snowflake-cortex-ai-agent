-- ============================================================================
-- PHASE 5: AUDIT INFRASTRUCTURE
-- ============================================================================
-- Four tables cover every dimension of agent observability:
--   AGENT_REGISTRY    — identity + authorization record for every agent
--   AGENT_INTERACTIONS — every question and answer
--   DATA_ACCESS_LOG   — which tables, which columns, how many rows
--   DERIVED_OUTPUTS   — synthesized multi-source insights (hash for dedup)
-- ============================================================================

-- 5.1 Agent registry
CREATE OR REPLACE TABLE AI_AGENT_DB.AUDIT.AGENT_REGISTRY (
    AGENT_ID               VARCHAR(100) PRIMARY KEY,
    AGENT_NAME             VARCHAR(200),
    AGENT_VERSION          VARCHAR(50),
    CREATED_BY             VARCHAR(100),
    CREATED_AT             TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    AUTHORIZED_ROLE        VARCHAR(100),
    SCOPE_DESCRIPTION      VARCHAR(1000),
    DATA_ACCESS_BOUNDARIES VARCHAR(2000),  -- VARIANT JSON: allowed schemas, denied cols, max rows
    EXPIRATION_DATE        TIMESTAMP_NTZ,
    STATUS                 VARCHAR(20) DEFAULT 'ACTIVE'
);

-- 5.2 Interaction log — every question and answer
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
    STATUS                VARCHAR(20),   -- SUCCESS | ERROR | BLOCKED | FLAGGED
    ERROR_MESSAGE         VARCHAR(2000),
    CREATED_AT            TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- 5.3 Data access audit trail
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

-- 5.4 Derived output tracking
--     OUTPUT_HASH detects repeated extraction attempts across sessions
--     (useful signal for catching prompt injection attacks)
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

-- 5.5 Register AGENT-001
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

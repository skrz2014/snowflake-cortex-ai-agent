-- ============================================================================
-- PHASE 6: DATA GOVERNANCE — ROW ACCESS, MASKING, TAGS
-- ============================================================================
-- These policies are enforced at the Snowflake ENGINE layer.
-- They apply regardless of what the application layer does.
--
-- CRITICAL: A policy that exists but is never attached does nothing.
-- Always run the ALTER TABLE statements below to attach policies.
-- ============================================================================

-- 6.1 Row Access Policy
--     AGENT_EXECUTOR can only see rows in allowed regions.
--     All other roles see all rows.
CREATE OR REPLACE ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY
AS (REGION VARCHAR) RETURNS BOOLEAN ->
    CASE
        WHEN CURRENT_ROLE() = 'AGENT_EXECUTOR'
            THEN REGION IN ('North America', 'EMEA', 'APAC', 'LATAM', 'Global')
        ELSE TRUE
    END;

-- 6.2 Masking Policy — redacts PII for agent and user roles
CREATE OR REPLACE MASKING POLICY AI_AGENT_DB.GOVERNANCE.PII_MASK
AS (VAL VARCHAR) RETURNS VARCHAR ->
    CASE
        WHEN CURRENT_ROLE() IN ('AGENT_EXECUTOR', 'AGENT_USER')
            THEN '***MASKED***'
        ELSE VAL
    END;

-- 6.3 Object tags for metadata governance
CREATE OR REPLACE TAG AI_AGENT_DB.GOVERNANCE.SENSITIVITY
    ALLOWED_VALUES 'PUBLIC', 'INTERNAL', 'CONFIDENTIAL', 'RESTRICTED';

CREATE OR REPLACE TAG AI_AGENT_DB.GOVERNANCE.AGENT_ACCESSIBLE
    ALLOWED_VALUES 'YES', 'NO';

-- 6.4 Tag the tables
ALTER TABLE AI_AGENT_DB.CURATED.PRODUCTS
    SET TAG AI_AGENT_DB.GOVERNANCE.AGENT_ACCESSIBLE = 'YES';
ALTER TABLE AI_AGENT_DB.CURATED.SALES
    SET TAG AI_AGENT_DB.GOVERNANCE.AGENT_ACCESSIBLE = 'YES';
ALTER TABLE AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
    SET TAG AI_AGENT_DB.GOVERNANCE.SENSITIVITY = 'INTERNAL';

-- 6.5 Attach Row Access Policy to tables
ALTER TABLE AI_AGENT_DB.CURATED.PRODUCTS
    ADD ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY ON (REGION);
ALTER TABLE AI_AGENT_DB.CURATED.SALES
    ADD ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY ON (REGION);

-- 6.6 Apply masking to the AUTHOR column (names are PII)
ALTER TABLE AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
    MODIFY COLUMN AUTHOR
    SET MASKING POLICY AI_AGENT_DB.GOVERNANCE.PII_MASK;

-- 6.7 Verify policies are attached
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.POLICY_REFERENCES
WHERE REF_DATABASE_NAME = 'AI_AGENT_DB';

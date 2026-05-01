-- ============================================================================
-- PHASE 3: CORTEX SEARCH SERVICE (RAG Knowledge Retrieval)
-- ============================================================================
-- After running this phase, wait ~2 minutes before Phase 10 validation.
-- The Cortex Search index build is asynchronous.
--
-- Validate state before proceeding:
--   SHOW CORTEX SEARCH SERVICES IN SCHEMA AI_AGENT_DB.AGENT;
--   Required: INDEXING_STATE = 'ACTIVE', SERVING_STATE = 'ACTIVE'
-- ============================================================================

CREATE OR REPLACE CORTEX SEARCH SERVICE AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH
    ON CONTENT                          -- column that gets embedded and indexed
    ATTRIBUTES CATEGORY, SOURCE         -- filterable metadata columns
    WAREHOUSE = AGENT_WH
    TARGET_LAG = '1 hour'               -- max index staleness; tune to update frequency
AS (
    SELECT
        DOC_ID,
        TITLE,
        CONTENT,
        CATEGORY,
        SOURCE,
        AUTHOR,
        CREATED_DATE
    FROM AI_AGENT_DB.CURATED.KNOWLEDGE_BASE
);

-- ============================================================================
-- PHASE 10: VALIDATION
-- ============================================================================
-- Run these after all phases 1-9 are complete.
-- Wait ~2 minutes after Phase 3 before running the search test.
-- ============================================================================

-- 10.1 Test Cortex Search — confirm RAG layer is live
SELECT PARSE_JSON(
    SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
        'AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH',
        '{
            "query": "What are the agent identity best practices?",
            "columns": ["TITLE", "CONTENT", "CATEGORY"],
            "limit": 3
        }'
    )
)['results'] AS SEARCH_RESULTS;
-- Expected: populated JSON with 3 result objects

-- 10.2 Verify agent is registered
SELECT * FROM AI_AGENT_DB.AUDIT.AGENT_REGISTRY;
-- Expected: 1 row, AGENT_ID = 'AGENT-001', STATUS = 'ACTIVE'

-- 10.3 Verify governance policies are attached
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.POLICY_REFERENCES
WHERE REF_DATABASE_NAME = 'AI_AGENT_DB';
-- Expected: rows for PRODUCTS and SALES (row access) + KNOWLEDGE_BASE (masking)

-- 10.4 Check Cortex Search service state
SHOW CORTEX SEARCH SERVICES IN SCHEMA AI_AGENT_DB.AGENT;
-- Required: INDEXING_STATE = 'ACTIVE', SERVING_STATE = 'ACTIVE'

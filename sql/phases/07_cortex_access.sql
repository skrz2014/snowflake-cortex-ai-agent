-- ============================================================================
-- PHASE 7: CORTEX AGENT ACCESS
-- ============================================================================

-- Grant database role that enables Cortex LLM access for AGENT_EXECUTOR
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE AGENT_EXECUTOR;

-- Cortex Agent REST API (for external application integration):
--   POST /api/v2/cortex/agent:run
--   Tools: cortex_analyst_text_to_sql (semantic view), cortex_search (knowledge)
--   Role:  AGENT_EXECUTOR (scoped identity — all policies inherited automatically)

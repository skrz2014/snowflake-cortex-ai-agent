-- ============================================================================
-- redeploy.sql — Redeploy Streamlit app without full reset
-- ============================================================================
-- Use this after any code change to app/streamlit_app.py.
-- Step 1: Paste the new app/streamlit_app.py contents in the $$ block below.
-- Step 2: Run the entire script.
-- ============================================================================

-- Step 1: Push updated code to stage
CALL AI_AGENT_DB.AGENT.UPLOAD_TO_STAGE(
    $$
<PASTE UPDATED app/streamlit_app.py CONTENTS HERE>
    $$,
    '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py'
);

-- Step 2: Recreate the Streamlit object to pick up the new file
CREATE OR REPLACE STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP
    FROM '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE'
    MAIN_FILE = 'streamlit_app.py'
    QUERY_WAREHOUSE = AGENT_WH;

ALTER STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP ADD LIVE VERSION FROM LAST;
GRANT USAGE ON STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP TO ROLE AGENT_USER;

-- ============================================================================
-- For surgical single-line fixes without a full redeploy, use:
--   CALL AI_AGENT_DB.AGENT.PATCH_STREAMLIT_APP('<find>', '<replace>');
-- ============================================================================

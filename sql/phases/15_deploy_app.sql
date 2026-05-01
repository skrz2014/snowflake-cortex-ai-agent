-- ============================================================================
-- PHASE 15: DEPLOY STREAMLIT APP
-- ============================================================================
-- Prerequisites: Phase 11 infrastructure must be deployed first.
-- The app source is at: app/streamlit_app.py in this repository.
--
-- To deploy, copy the contents of app/streamlit_app.py and paste it
-- into the $$ delimited block below, replacing <PASTE APP CODE HERE>.
-- ============================================================================

-- Step 1: Upload the app code to the stage
CALL AI_AGENT_DB.AGENT.UPLOAD_TO_STAGE(
    $$
<PASTE app/streamlit_app.py CONTENTS HERE>
    $$,
    '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py'
);

-- Step 2: Create / recreate the Streamlit app object
CREATE OR REPLACE STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP
    FROM '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE'
    MAIN_FILE = 'streamlit_app.py'
    QUERY_WAREHOUSE = AGENT_WH;

ALTER STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP ADD LIVE VERSION FROM LAST;
GRANT USAGE ON STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP TO ROLE AGENT_USER;

-- ============================================================================
-- To redeploy after a code change, repeat Steps 1 and 2 above.
-- For surgical fixes without a full redeploy:
--   CALL AI_AGENT_DB.AGENT.PATCH_STREAMLIT_APP('<find>', '<replace>');
-- ============================================================================

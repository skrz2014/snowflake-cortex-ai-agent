-- ============================================================================
-- PHASE 11: STREAMLIT APP INFRASTRUCTURE AND STORED PROCEDURES
-- ============================================================================

-- 11.1 Stage for Streamlit files
CREATE STAGE IF NOT EXISTS AI_AGENT_DB.AGENT.STREAMLIT_STAGE
    DIRECTORY = (ENABLE = TRUE);

-- 11.2 Helper: upload any Python string directly to the stage.
--      Using a stored procedure avoids the dollar-sign escaping issues
--      that arise when embedding large Python files inside a SQL $$ block.
CREATE OR REPLACE PROCEDURE AI_AGENT_DB.AGENT.UPLOAD_TO_STAGE(
    content    STRING,
    stage_path STRING
)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
EXECUTE AS CALLER
AS
$$
import io

def run(session, content, stage_path):
    input_stream = io.BytesIO(content.encode('utf-8'))
    session.file.put_stream(
        input_stream,
        stage_path,
        auto_compress=False,
        overwrite=True
    )
    return 'Uploaded to ' + stage_path
$$;

-- 11.3 Email notification integration
--      Replace 'your-email@example.com' with a verified recipient address.
CREATE OR REPLACE NOTIFICATION INTEGRATION AGENT_EMAIL_INTEGRATION
    TYPE = EMAIL
    ENABLED = TRUE
    ALLOWED_RECIPIENTS = ('your-email@example.com');

-- 11.4 Email-sending stored procedure
--      Streamlit calls this procedure rather than SYSTEM$SEND_EMAIL directly,
--      because SYSTEM$SEND_EMAIL does not support parameterised inputs in
--      warehouse-runtime Python.
CREATE OR REPLACE PROCEDURE AI_AGENT_DB.AGENT.SEND_CHAT_EMAIL(
    recipient    STRING,
    subject_line STRING,
    body_html    STRING
)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
EXECUTE AS CALLER
AS
$$
def run(session, recipient, subject_line, body_html):
    try:
        session.sql("""
            CALL SYSTEM$SEND_EMAIL(
                'AGENT_EMAIL_INTEGRATION',
                ?,
                ?,
                ?,
                'text/html'
            )
        """, params=[recipient, subject_line, body_html]).collect()
        return 'sent'
    except Exception as e:
        return 'error: ' + str(e)
$$;

-- 11.5 In-place patch utility — find-and-replace on the deployed app file.
--      Useful for surgical fixes without a full redeployment cycle.
CREATE OR REPLACE PROCEDURE AI_AGENT_DB.AGENT.PATCH_STREAMLIT_APP(
    find_str    STRING,
    replace_str STRING
)
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
EXECUTE AS CALLER
AS
$$
import io

def run(session, find_str, replace_str):
    content = session.file.get_stream(
        '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py'
    ).read().decode('utf-8')
    if find_str not in content:
        return 'NOT FOUND: ' + find_str[:50]
    content = content.replace(find_str, replace_str)
    input_stream = io.BytesIO(content.encode('utf-8'))
    session.file.put_stream(
        input_stream,
        '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py',
        auto_compress=False,
        overwrite=True
    )
    return 'Patched successfully'
$$;

-- 11.6 Create the Streamlit app object (warehouse runtime — trial compatible)
CREATE OR REPLACE STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP
    FROM '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE'
    MAIN_FILE = 'streamlit_app.py'
    QUERY_WAREHOUSE = AGENT_WH;

ALTER STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP ADD LIVE VERSION FROM LAST;
GRANT USAGE ON STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP TO ROLE AGENT_USER;

-- 11.7 Additional grants for AGENT_USER to query the AGENT schema
GRANT SELECT ON ALL    TABLES IN SCHEMA AI_AGENT_DB.AGENT TO ROLE AGENT_USER;
GRANT SELECT ON FUTURE TABLES IN SCHEMA AI_AGENT_DB.AGENT TO ROLE AGENT_USER;
GRANT SELECT ON ALL    VIEWS  IN SCHEMA AI_AGENT_DB.AGENT TO ROLE AGENT_USER;

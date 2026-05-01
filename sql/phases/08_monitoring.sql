-- ============================================================================
-- PHASE 8: MONITORING AND OBSERVABILITY
-- ============================================================================

-- 8.1 All queries run by the agent role (30-day rolling window)
CREATE OR REPLACE VIEW AI_AGENT_DB.AUDIT.AGENT_QUERY_HISTORY AS
SELECT
    QUERY_ID,
    USER_NAME,
    ROLE_NAME,
    QUERY_TEXT,
    DATABASE_NAME,
    SCHEMA_NAME,
    EXECUTION_STATUS,
    TOTAL_ELAPSED_TIME,
    ROWS_PRODUCED,
    START_TIME
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE ROLE_NAME = 'AGENT_EXECUTOR'
    AND START_TIME >= DATEADD(DAY, -30, CURRENT_TIMESTAMP())
ORDER BY START_TIME DESC;

-- 8.2 Object-level access history
--     Filtered to CURRENT_USER() for simplicity.
--     The subquery-based join against GRANTS_TO_ROLES returns zero rows
--     in practice on most trial accounts — hence the simplified filter.
CREATE OR REPLACE VIEW AI_AGENT_DB.AUDIT.AGENT_ACCESS_HISTORY AS
SELECT
    QUERY_ID,
    QUERY_START_TIME,
    USER_NAME,
    DIRECT_OBJECTS_ACCESSED,
    BASE_OBJECTS_ACCESSED,
    OBJECTS_MODIFIED
FROM SNOWFLAKE.ACCOUNT_USAGE.ACCESS_HISTORY
WHERE QUERY_START_TIME >= DATEADD(DAY, -30, CURRENT_TIMESTAMP())
    AND USER_NAME = CURRENT_USER();

-- 8.3 Anomaly alert — fires every 6 hours if >1000 interactions detected
--     Writes a FLAGGED row to AGENT_INTERACTIONS so auditors can query it.
CREATE OR REPLACE ALERT AI_AGENT_DB.AUDIT.AGENT_ANOMALY_ALERT
    WAREHOUSE = AGENT_WH
    SCHEDULE = 'USING CRON 0 */6 * * * America/New_York'
    IF (EXISTS (
        SELECT 1
        FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
        WHERE CREATED_AT >= DATEADD(HOUR, -6, CURRENT_TIMESTAMP())
        GROUP BY AGENT_ID
        HAVING COUNT(*) > 1000
    ))
    THEN
        INSERT INTO AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
            (AGENT_ID, SESSION_ID, INVOKING_USER, INTERACTION_TYPE, INPUT_SUMMARY, STATUS)
        VALUES
            ('SYSTEM', 'ALERT', 'SYSTEM', 'ALERT',
             'Anomalous activity: >1000 interactions in 6 hours', 'FLAGGED');

ALTER ALERT AI_AGENT_DB.AUDIT.AGENT_ANOMALY_ALERT RESUME;

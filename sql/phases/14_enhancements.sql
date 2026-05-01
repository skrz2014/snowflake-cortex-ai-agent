-- ============================================================================
-- PHASE 14: RECOMMENDED ENHANCEMENTS
-- ============================================================================

-- 14.1 Resource Monitor — prevents runaway credit consumption
--      On a 30-day trial this is essential. One runaway loop can drain the
--      entire credit balance with no warning.
CREATE OR REPLACE RESOURCE MONITOR AGENT_WH_MONITOR
    WITH CREDIT_QUOTA = 50
    FREQUENCY = MONTHLY
    START_TIMESTAMP = IMMEDIATELY
    TRIGGERS
        ON 75  PERCENT DO NOTIFY
        ON 90  PERCENT DO SUSPEND
        ON 100 PERCENT DO SUSPEND_IMMEDIATE;

ALTER WAREHOUSE AGENT_WH SET RESOURCE_MONITOR = AGENT_WH_MONITOR;

-- 14.2 Read-only analyst role for BI/reporting users
CREATE ROLE IF NOT EXISTS AGENT_ANALYST;
GRANT USAGE  ON DATABASE  AI_AGENT_DB                        TO ROLE AGENT_ANALYST;
GRANT USAGE  ON SCHEMA    AI_AGENT_DB.CURATED                TO ROLE AGENT_ANALYST;
GRANT SELECT ON ALL    TABLES IN SCHEMA AI_AGENT_DB.CURATED  TO ROLE AGENT_ANALYST;
GRANT SELECT ON FUTURE TABLES IN SCHEMA AI_AGENT_DB.CURATED  TO ROLE AGENT_ANALYST;
GRANT USAGE  ON WAREHOUSE AGENT_WH                           TO ROLE AGENT_ANALYST;
GRANT ROLE   AGENT_ANALYST TO ROLE SYSADMIN;

-- 14.3 Unique constraint on agent names (prevents duplicate registrations)
ALTER TABLE AI_AGENT_DB.AUDIT.AGENT_REGISTRY
    ADD CONSTRAINT UQ_AGENT_NAME UNIQUE (AGENT_NAME);

-- 14.4 Enhanced anomaly alert with email notification
--      Supersedes the Phase 8 alert — adds SYSTEM$SEND_EMAIL on trigger.
--      Replace 'your-email@example.com' with a verified recipient address.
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
        BEGIN
            INSERT INTO AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
                (AGENT_ID, SESSION_ID, INVOKING_USER, INTERACTION_TYPE, INPUT_SUMMARY, STATUS)
            VALUES
                ('SYSTEM', 'ALERT', 'SYSTEM', 'ALERT',
                 'Anomalous activity: >1000 interactions in 6 hours', 'FLAGGED');

            CALL SYSTEM$SEND_EMAIL(
                'AGENT_EMAIL_INTEGRATION',
                'your-email@example.com',
                'Agent Anomaly Detected',
                'More than 1000 agent interactions detected in 6 hours. '
                || 'Review AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS.'
            );
        END;

ALTER ALERT AI_AGENT_DB.AUDIT.AGENT_ANOMALY_ALERT RESUME;

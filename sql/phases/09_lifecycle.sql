-- ============================================================================
-- PHASE 9: LIFECYCLE MANAGEMENT
-- ============================================================================

-- 9.1 Auto-expire stale agent registrations (nightly at midnight ET)
CREATE OR REPLACE TASK AI_AGENT_DB.GOVERNANCE.EXPIRE_AGENTS
    WAREHOUSE = AGENT_WH
    SCHEDULE = 'USING CRON 0 0 * * * America/New_York'
AS
    UPDATE AI_AGENT_DB.AUDIT.AGENT_REGISTRY
    SET STATUS = 'EXPIRED'
    WHERE EXPIRATION_DATE < CURRENT_TIMESTAMP()
        AND STATUS = 'ACTIVE';

ALTER TASK AI_AGENT_DB.GOVERNANCE.EXPIRE_AGENTS RESUME;

-- 9.2 Archive audit logs then delete from hot table
--     The archive-before-delete pattern is required by most compliance frameworks.
--     A bare DELETE permanently destroys records — do not use it.
--     Runs: Sunday 02:00 ET. Retention: 90 days in hot table, indefinite in archive.
CREATE TABLE IF NOT EXISTS AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS_ARCHIVE
    LIKE AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS;

CREATE OR REPLACE TASK AI_AGENT_DB.GOVERNANCE.ARCHIVE_AUDIT_LOGS
    WAREHOUSE = AGENT_WH
    SCHEDULE = 'USING CRON 0 2 * * 0 America/New_York'
AS
BEGIN
    INSERT INTO AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS_ARCHIVE
        SELECT * FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
        WHERE CREATED_AT < DATEADD(DAY, -90, CURRENT_TIMESTAMP());

    DELETE FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
        WHERE CREATED_AT < DATEADD(DAY, -90, CURRENT_TIMESTAMP());
END;

ALTER TASK AI_AGENT_DB.GOVERNANCE.ARCHIVE_AUDIT_LOGS RESUME;

-- 9.3 Account-level execute grants
--     Without these, ALTER ALERT/TASK RESUME succeeds silently but never executes.
GRANT EXECUTE ALERT ON ACCOUNT TO ROLE AGENT_ADMIN;
GRANT EXECUTE TASK  ON ACCOUNT TO ROLE AGENT_ADMIN;

# Deployment Guide

## Prerequisites

- Snowflake account (trial or paid)
- `SYSADMIN` and `SECURITYADMIN` roles available
- Cortex AI enabled in your region

## Deployment order

Run phases **sequentially**. Each phase depends on the previous one.

```
Phase 1  → Foundation (database, warehouse, roles)
Phase 2  → Data layer (tables + seed data)
Phase 3  → Cortex Search Service    ← ⏳ wait ~2 min
Phase 4  → Semantic View
Phase 5  → Audit tables + agent registration
Phase 6  → Governance policies
Phase 7  → Cortex access grant
Phase 8  → Monitoring views + anomaly alert
Phase 9  → Lifecycle tasks
Phase 10 → Validation smoke tests
Phase 11 → Streamlit infrastructure
Phase 14 → Enhancements (resource monitor, analyst role)
Phase 15 → Deploy Streamlit app
```

## Deploy the Streamlit app

1. Open `sql/phases/15_deploy_app.sql`
2. Copy the full contents of `app/streamlit_app.py`
3. Paste into the `$$` block in the `UPLOAD_TO_STAGE` call
4. Run the script

## After deployment

1. Open **Snowsight → Streamlit → SALES_AGENT_APP**
2. Check the **Governance dashboard** tab — registry entry should show `AGENT-001 | ACTIVE`
3. Ask: *"Total revenue by region"* — a logged interaction should appear in the dashboard

## Redeploying after code changes

```sql
-- Use scripts/redeploy.sql — paste new code and run
-- OR for single-line surgical fixes:
CALL AI_AGENT_DB.AGENT.PATCH_STREAMLIT_APP('<find>', '<replace>');
```

## Email setup

Update `ALLOWED_RECIPIENTS` in Phase 11 and Phase 14 to a verified email address in your Snowflake account settings.

## Grant access to other users

```sql
GRANT ROLE AGENT_USER    TO USER <username>;
GRANT ROLE AGENT_AUDITOR TO USER <reviewer>;
```

# Governance Model

## Why governance matters for AI agents

Real governance means:
1. The agent has a **verifiable identity** with an expiration date
2. Data access is **enforced at the policy layer**, not trusted from the application
3. Every interaction is **logged and queryable**
4. **Cost is capped** before it can spiral
5. Stale agents **expire automatically**

## Policy enforcement layers

### Engine layer (Snowflake enforces — application cannot bypass)

| Policy | Type | Applied to | Effect |
|---|---|---|---|
| `AGENT_ROW_POLICY` | Row Access Policy | `PRODUCTS.REGION`, `SALES.REGION` | AGENT_EXECUTOR sees only allowed regions |
| `PII_MASK` | Masking Policy | `KNOWLEDGE_BASE.AUTHOR` | AGENT_EXECUTOR and AGENT_USER see `***MASKED***` |

### Application layer (defense-in-depth)

| Guard | Location | Effect |
|---|---|---|
| `is_safe_sql()` | `streamlit_app.py` | Blocks DML/DDL — checks prefix allowlist + keyword blocklist |
| `MAX_SESSION_Q = 100` | `streamlit_app.py` | Rate limits per session |
| `@st.cache_data` | `streamlit_app.py` | Deduplicates identical LLM and SQL calls within TTL |

## Audit tables

| Table | Contents |
|---|---|
| `AUDIT.AGENT_REGISTRY` | Identity, scope, expiry, status per agent |
| `AUDIT.AGENT_INTERACTIONS` | Every prompt + response, status (SUCCESS/ERROR/BLOCKED/FLAGGED) |
| `AUDIT.DATA_ACCESS_LOG` | Table accessed, row count, purpose per query |
| `AUDIT.DERIVED_OUTPUTS` | Synthesized insights + SHA hash for dedup detection |

## Lifecycle automation

| Task | Schedule | Action |
|---|---|---|
| `EXPIRE_AGENTS` | Nightly 00:00 ET | Sets `STATUS = 'EXPIRED'` for agents past expiry date |
| `ARCHIVE_AUDIT_LOGS` | Weekly Sunday 02:00 ET | Archive-before-delete — 90-day hot retention |

## Cost control

`RESOURCE MONITOR AGENT_WH_MONITOR` attached to `AGENT_WH`:
- 75% quota → notify
- 90% quota → suspend
- 100% quota → suspend_immediate

## Querying the audit trail

```sql
-- As AGENT_AUDITOR:

-- All blocked/flagged events
SELECT * FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
WHERE STATUS IN ('BLOCKED', 'FLAGGED', 'ERROR')
ORDER BY CREATED_AT DESC;

-- Tables accessed and row counts
SELECT TABLE_ACCESSED, SUM(ROW_COUNT_RETURNED) AS TOTAL_ROWS
FROM AI_AGENT_DB.AUDIT.DATA_ACCESS_LOG
GROUP BY TABLE_ACCESSED ORDER BY TOTAL_ROWS DESC;

-- Agent expiry status
SELECT AGENT_ID, AGENT_NAME, STATUS,
       DATEDIFF(DAY, CURRENT_TIMESTAMP(), EXPIRATION_DATE) AS DAYS_REMAINING
FROM AI_AGENT_DB.AUDIT.AGENT_REGISTRY;
```

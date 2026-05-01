# Architecture

## System overview

```
USER ──► Streamlit in Snowflake (SiS)
              │
              ▼
         AGENT_EXECUTOR role (scoped identity, 30-day expiry)
              │
              ├── SNOWFLAKE.CORTEX.COMPLETE()     LLM reasoning
              ├── CORTEX SEARCH SERVICE           RAG knowledge retrieval
              │       └── ON CONTENT              embedded column
              │           ATTRIBUTES CATEGORY, SOURCE
              │
              └── Guardrails
                    ├── Row Access Policy  (engine-layer, REGION filter)
                    ├── Masking Policy     (engine-layer, PII on AUTHOR)
                    └── SQL blocklist      (application-layer, DML guard)

AUDIT LAYER
  ├── AUDIT.AGENT_REGISTRY         agent identity + expiry
  ├── AUDIT.AGENT_INTERACTIONS     every question + answer
  ├── AUDIT.DATA_ACCESS_LOG        table + row count per query
  └── AUDIT.DERIVED_OUTPUTS        synthesized insights + hash

LIFECYCLE
  ├── TASK EXPIRE_AGENTS           nightly — marks expired agents
  ├── TASK ARCHIVE_AUDIT_LOGS      weekly — archive-before-delete, 90-day retention
  └── ALERT AGENT_ANOMALY_ALERT    6-hourly — fires if >1000 interactions detected

COST CONTROL
  └── RESOURCE MONITOR AGENT_WH_MONITOR
        75%  → notify
        90%  → suspend
        100% → suspend_immediate
```

## Schema design

| Schema | Purpose | Accessible by |
|---|---|---|
| `RAW` | Raw ingestion (unused in this demo) | AGENT_ADMIN |
| `CURATED` | Clean data the agent can read | AGENT_EXECUTOR (SELECT only) |
| `AGENT` | Cortex services, semantic view, Streamlit app | AGENT_EXECUTOR, AGENT_USER |
| `AUDIT` | All interaction and access logs | AGENT_AUDITOR (read), AGENT_ADMIN (write via proc) |
| `GOVERNANCE` | Policies and tags | Applied by engine; AGENT_ADMIN manages |

## Data flow per query type

### SQL analytics query

```
User prompt
  → cortex_complete() generates {"action":"sql","query":"SELECT ..."}
  → is_safe_sql() validates prefix and blocklist
  → run_analytics_query() executes against CURATED tables
       [Row Access Policy fires at engine layer]
  → summarize_results() generates natural-language summary
  → log_data_access() writes to DATA_ACCESS_LOG
  → log_interaction() writes to AGENT_INTERACTIONS
  → Response rendered in Streamlit chat bubble
```

### Knowledge search query

```
User prompt
  → cortex_complete() generates {"action":"search","query":"..."}
  → search_knowledge() calls CORTEX.SEARCH_PREVIEW()
       [Embedding + vector similarity search]
  → summarize_results() synthesizes top-3 documents
  → log_interaction() writes to AGENT_INTERACTIONS
  → Response rendered with source document expander
```

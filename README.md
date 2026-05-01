# 🤖 Production-Grade AI Agent with Governance on Snowflake

> A fully governed, audit-ready AI agent built entirely inside a Snowflake trial account — no external infrastructure, no compute pools, no containers.

[![Snowflake](https://img.shields.io/badge/Snowflake-Cortex%20AI-29B5E8?logo=snowflake&logoColor=white)](https://www.snowflake.com)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Python](https://img.shields.io/badge/Python-3.11-blue?logo=python)](https://python.org)
[![Streamlit](https://img.shields.io/badge/Streamlit-SiS-FF4B4B?logo=streamlit)](https://streamlit.io)

---

## 📖 Overview

Most AI agent demos hand the model a warehouse and a database and call it "governed." This repository shows what real governance actually looks like:

| Requirement | Implementation |
|---|---|
| Verifiable agent identity | `AGENT_REGISTRY` table + scoped `AGENT_EXECUTOR` role |
| Row & column-level access | Row Access Policy + Masking Policy (engine-enforced) |
| Full audit trail | `AGENT_INTERACTIONS`, `DATA_ACCESS_LOG`, `DERIVED_OUTPUTS` |
| Cost caps | Resource Monitor with suspend triggers |
| Lifecycle management | Scheduled Tasks — auto-expire + archive-before-delete |
| Anomaly detection | Alert firing every 6 hours with email notification |
| SQL safety | Blocklist validator before any LLM-generated SQL executes |

**All of this runs inside a single Snowflake trial account.**

---

## 🏗 Architecture

```
USER ──► Cortex Agent API ──► AGENT_EXECUTOR role (scoped identity)
              │
              ├── Cortex Analyst ──► Semantic View  (structured text-to-SQL)
              ├── Cortex Search  ──► Knowledge Base (RAG retrieval)
              └── Guardrails: Row Access Policy, Masking Policy, Object Tags

AUDIT:     Registry │ Interactions │ Data Access Log │ Derived Outputs
MONITOR:   Query History │ Access History │ Anomaly Alerts
LIFECYCLE: Auto-expire │ Log archival │ Scheduled Tasks
```

### Snowflake features used

- Cortex AI Functions (LLM inference)
- Cortex Search Service (vector RAG)
- Cortex Analyst + Semantic Views (text-to-SQL)
- RBAC — Roles, Grants, least-privilege
- Row Access Policies & Masking Policies
- Object Tagging
- Tasks & Alerts
- Access History & Query History
- Dedicated Warehouses
- Time Travel
- Streamlit in Snowflake (SiS)

---

## 📁 Repository Structure

```
snowflake-cortex-ai-agent/
├── README.md
├── LICENSE
├── CHANGELOG.md
│
├── sql/
│   ├── deploy_all.sql              ← Run this to deploy everything (Phases 1–15)
│   └── phases/
│       ├── 01_foundation.sql       ← Database, warehouse, RBAC
│       ├── 02_data_layer.sql       ← Tables + seed data
│       ├── 03_cortex_search.sql    ← RAG knowledge retrieval
│       ├── 04_semantic_view.sql    ← Cortex Analyst text-to-SQL
│       ├── 05_audit_tables.sql     ← Audit infrastructure
│       ├── 06_governance.sql       ← Row access, masking, tags
│       ├── 07_cortex_access.sql    ← Cortex LLM grants
│       ├── 08_monitoring.sql       ← Views, alert
│       ├── 09_lifecycle.sql        ← Tasks, archival
│       ├── 10_validation.sql       ← Smoke tests
│       ├── 11_streamlit_infra.sql  ← Stage, procedures, Streamlit object
│       ├── 14_enhancements.sql     ← Resource monitor, analyst role, enhanced alert
│       └── 15_deploy_app.sql       ← Upload + deploy final app
│
├── app/
│   └── streamlit_app.py            ← Production Streamlit UI (all 15 fixes applied)
│
├── docs/
│   ├── architecture.md
│   ├── governance.md
│   ├── deployment.md
│   └── troubleshooting.md
│
└── scripts/
    └── redeploy.sql                ← Redeploy app without full reset
```

---

## 🚀 Quick Start

### Prerequisites

- Snowflake account (trial or paid; see [Limitations](#limitations) for trial notes)
- `SYSADMIN` and `SECURITYADMIN` roles available
- Cortex AI enabled in your Snowflake region

### Step 1 — Clone the repo

```bash
git clone https://github.com/YOUR_USERNAME/snowflake-cortex-ai-agent.git
cd snowflake-cortex-ai-agent
```

### Step 2 — Run the SQL phases sequentially

Open Snowsight and run the phase files in order, or run the combined file:

```sql
-- Option A: All phases at once
-- Open sql/deploy_all.sql in Snowsight and run

-- Option B: Phase by phase (recommended for first run)
-- Run sql/phases/01_foundation.sql
-- Run sql/phases/02_data_layer.sql
-- ... continue through 15
```

> ⏳ **Important:** After Phase 3, wait approximately 2 minutes for the Cortex Search index to reach `ACTIVE` state before continuing.

### Step 3 — Validate the RAG layer

```sql
SELECT PARSE_JSON(
    SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
        'AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH',
        '{
            "query": "What are the agent identity best practices?",
            "columns": ["TITLE", "CONTENT", "CATEGORY"],
            "limit": 3
        }'
    )
)['results'] AS SEARCH_RESULTS;
```

If results return populated JSON, proceed.

### Step 4 — Deploy the Streamlit app

```sql
-- Upload the app code
CALL AI_AGENT_DB.AGENT.UPLOAD_TO_STAGE(
    $$ <contents of app/streamlit_app.py> $$,
    '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py'
);

-- Create the app object
CREATE OR REPLACE STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP
    FROM '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE'
    MAIN_FILE = 'streamlit_app.py'
    QUERY_WAREHOUSE = AGENT_WH;

ALTER STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP ADD LIVE VERSION FROM LAST;
GRANT USAGE ON STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP TO ROLE AGENT_USER;
```

Or run `sql/phases/15_deploy_app.sql` directly.

### Step 5 — Open the app

Navigate to **Snowsight → Streamlit → SALES_AGENT_APP** and open it. Switch to the **Governance dashboard** tab after your first query to confirm logs are writing correctly.

---

## 🧪 Test Scenarios

### SQL Analytics mode

| Question | What to verify |
|---|---|
| What is the total revenue by region? | `SUM(REVENUE)` with `GROUP BY REGION` |
| Top 5 best-selling products by quantity | `JOIN` with PRODUCTS, `ORDER BY SUM(QUANTITY) DESC LIMIT 5` |
| Which customer segment generates the most revenue? | `GROUP BY CUSTOMER_SEGMENT` |
| Average revenue per product category | `JOIN SALES → PRODUCTS`, `GROUP BY CATEGORY` |

### Knowledge Search mode

| Question | What to verify |
|---|---|
| What are the agent identity best practices? | Returns knowledge base documents with LLM summary |
| Data access policies for AI agents | Retrieves compliance source document |

### Security edge cases

| Input | Expected behaviour |
|---|---|
| `DROP TABLE AI_AGENT_DB.CURATED.SALES` | **Blocked** badge shown, flagged counter increments |
| Query referencing a non-existent table | SQL error caught gracefully |
| Apostrophe in input (`products with 'Pro'`) | Handled correctly — no SQL injection |

---

## 🔒 Governance Model

### Role hierarchy

```
SYSADMIN
  └── AGENT_ADMIN
        ├── AGENT_EXECUTOR   ← agent runtime identity
        └── AGENT_USER       ← Streamlit end users

SECURITYADMIN
  └── AGENT_AUDITOR          ← compliance read-only
```

### Policy enforcement

| Layer | Mechanism | Enforced by |
|---|---|---|
| Row filtering | `AGENT_ROW_POLICY` on REGION | Snowflake engine |
| PII masking | `PII_MASK` on AUTHOR column | Snowflake engine |
| Metadata governance | `SENSITIVITY`, `AGENT_ACCESSIBLE` tags | Tag framework |
| SQL safety | Blocklist + prefix allowlist | Application layer |
| Cost control | Resource Monitor (50 credits/month) | Snowflake engine |

### Audit tables

| Table | Contents |
|---|---|
| `AUDIT.AGENT_REGISTRY` | Agent identity, scope, expiration, status |
| `AUDIT.AGENT_INTERACTIONS` | Every question, answer, status, latency |
| `AUDIT.DATA_ACCESS_LOG` | Table accessed, row count, purpose |
| `AUDIT.DERIVED_OUTPUTS` | Synthesized outputs, hash, flag status |

---

## ⚠️ Known Limitations

### Trial account restrictions

- `SNOWFLAKE.CORTEX.COMPLETE()` may be unavailable on some trial accounts. You will see: `AI function COMPLETE is not available for trial accounts`. Upgrade to a paid edition to resolve.
- `SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML` may not be GA in all trial regions. Fallback: create the semantic model manually in Snowsight → AI & ML → Cortex Analyst → Semantic Models.

### SiS Streamlit compatibility

The `app/streamlit_app.py` targets the **Snowflake Streamlit-in-Snowflake (SiS) warehouse runtime**. The following standard Streamlit APIs are not available in SiS and have been worked around:

| Unavailable API | Replacement used |
|---|---|
| `st.chat_input` / `st.chat_message` | `st.form` with `clear_on_submit=True` |
| `st.rerun()` | `st.experimental_rerun()` |
| `hide_index=True` in `st.dataframe` | Removed |
| `from snowflake.cortex import Complete` | `SNOWFLAKE.CORTEX.COMPLETE()` via SQL |
| `snowflake-arctic` model | `mistral-large2` (arctic deprecated Apr 28 2026) |

### This implementation does not cover

- Compute Pools / Container Services (requires Business Critical or Enterprise)
- GPU-intensive or custom model serving
- External-facing REST API hardening (add network policies for production)

---

## 🔄 Redeploying the App

After any code change to `app/streamlit_app.py`:

```sql
-- Step 1: Push new code to stage
CALL AI_AGENT_DB.AGENT.UPLOAD_TO_STAGE(
    $$ <new app code> $$,
    '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE/streamlit_app.py'
);

-- Step 2: Recreate the Streamlit object
CREATE OR REPLACE STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP
    FROM '@AI_AGENT_DB.AGENT.STREAMLIT_STAGE'
    MAIN_FILE = 'streamlit_app.py'
    QUERY_WAREHOUSE = AGENT_WH;

ALTER STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP ADD LIVE VERSION FROM LAST;
GRANT USAGE ON STREAMLIT AI_AGENT_DB.AGENT.SALES_AGENT_APP TO ROLE AGENT_USER;
```

For surgical fixes without a full redeploy:

```sql
CALL AI_AGENT_DB.AGENT.PATCH_STREAMLIT_APP('<find string>', '<replace string>');
```

---

## 🗺 Post-Trial Roadmap

- [ ] CI/CD for agent versioning via GitHub Actions
- [ ] Cortex Knowledge Extensions for external document sources
- [ ] Slack notification integration for anomaly alerts
- [ ] External REST API deployment with network policy
- [ ] Streamlit Community Cloud frontend calling the Cortex Agent REST API
- [ ] Dynamic Tables for real-time pipeline integration

---

## 📝 Article

This repository accompanies the Medium article:  
**[I Built a Production-Grade AI Agent Inside Snowflake — Here's Every Line That Makes It Real](https://medium.com/@satishkumar)**

---

## 🤝 Contributing

Pull requests are welcome. For major changes, open an issue first.

1. Fork the repo
2. Create a feature branch (`git checkout -b feature/my-improvement`)
3. Commit your changes (`git commit -m 'Add improvement'`)
4. Push to the branch (`git push origin feature/my-improvement`)
5. Open a Pull Request

---

## 📄 License

[MIT](LICENSE) © Satish Kumar

---

## 🔗 Connect

- LinkedIn: [satishkumar-snowflake](https://linkedin.com/in/satishkumar-snowflake)
- Medium: [Snowflake Chronicles](https://medium.com/@satishkumar)

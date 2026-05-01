# Troubleshooting

## Common errors and fixes

---

### `AI function COMPLETE is not available for trial accounts`

**Cause:** `SNOWFLAKE.CORTEX.COMPLETE()` is not available on some Snowflake trial accounts.

**Fix:** Upgrade to a paid edition, or contact Snowflake support to enable Cortex AI on your trial. This is an account-level restriction — no code change will resolve it.

---

### `SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML` returns an error or no-op

**Cause:** The procedure may not be GA in your trial region.

**Fix:**
1. Go to **Snowsight → AI & ML → Cortex Analyst → Semantic Models**
2. Click **Create** and build the model visually, or upload the YAML from `sql/phases/04_semantic_view.sql` directly
3. Reference the model file path in the Streamlit app if using the REST API path

---

### Cortex Search returns empty results

**Cause:** The index has not finished building. Index state must be `ACTIVE`.

**Fix:** Wait ~2 minutes after Phase 3, then run:

```sql
SHOW CORTEX SEARCH SERVICES IN SCHEMA AI_AGENT_DB.AGENT;
-- Wait until: INDEXING_STATE = 'ACTIVE', SERVING_STATE = 'ACTIVE'
```

Then re-run the Phase 10 validation query.

---

### `NameError: name 'send_chat_email' is not defined`

**Cause:** In an older version of the app, `send_chat_email` was defined after `with st.sidebar:`. Python executes top-to-bottom; the sidebar block runs before the function is defined.

**Fix:** The production `app/streamlit_app.py` in this repo places `send_chat_email` above the sidebar block. If you are patching a deployed version:

```sql
-- Move the function definition above the sidebar block using PATCH_STREAMLIT_APP
-- or redeploy the full app from app/streamlit_app.py
```

---

### `st.rerun()` causes a crash in SiS

**Cause:** `st.rerun()` does not exist in the Streamlit version bundled with Snowflake's SiS warehouse runtime.

**Fix:** Use `st.experimental_rerun()`. Already applied in `app/streamlit_app.py`.

---

### `st.chat_input` / `st.chat_message` not found

**Cause:** These widgets are not available in the SiS warehouse runtime.

**Fix:** Use `st.form(clear_on_submit=True)` with `st.text_input` + `st.form_submit_button`. Already applied in `app/streamlit_app.py`.

---

### `Column 'ROWS' is a reserved keyword` in governance queries

**Cause:** `ROWS` is a reserved SQL keyword in Snowflake. Selecting `ROW_COUNT_RETURNED AS ROWS` fails.

**Fix:** Use `ROW_COUNT_RETURNED AS ROW_CNT`. Already applied in `app/streamlit_app.py`.

---

### Tasks and Alerts resume successfully but never fire

**Cause:** `EXECUTE TASK` and `EXECUTE ALERT` are account-level privileges. Without them, `ALTER TASK RESUME` and `ALTER ALERT RESUME` succeed silently but the task/alert never actually executes.

**Fix:** Run as SYSADMIN:

```sql
GRANT EXECUTE ALERT ON ACCOUNT TO ROLE AGENT_ADMIN;
GRANT EXECUTE TASK  ON ACCOUNT TO ROLE AGENT_ADMIN;
```

This is included in Phase 9 of both `deploy_all.sql` and the phase files.

---

### Row Access Policy is attached but not filtering rows

**Cause:** The policy was created but not attached to the table. A policy that exists but is not attached does nothing — Snowflake does not error.

**Fix:** Verify attachment:

```sql
SELECT * FROM SNOWFLAKE.ACCOUNT_USAGE.POLICY_REFERENCES
WHERE REF_DATABASE_NAME = 'AI_AGENT_DB';
```

If PRODUCTS and SALES are not in the results, re-run Phase 6:

```sql
ALTER TABLE AI_AGENT_DB.CURATED.PRODUCTS
    ADD ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY ON (REGION);
ALTER TABLE AI_AGENT_DB.CURATED.SALES
    ADD ROW ACCESS POLICY AI_AGENT_DB.GOVERNANCE.AGENT_ROW_POLICY ON (REGION);
```

---

### `snowflake-arctic` model errors or low-quality responses

**Cause:** The `snowflake-arctic` model was deprecated on April 28, 2026.

**Fix:** Use `mistral-large2` (default in `app/streamlit_app.py`). Other options: `llama3-70b`, `mistral-7b`.

---

### LLM generates SQL referencing `TOTAL_AMOUNT` or `CUSTOMERS` table

**Cause:** The system prompt in an older version referenced incorrect schema (the v1 uploaded app used a different schema design).

**Fix:** The `app/streamlit_app.py` in this repo uses the correct schema:
- Revenue column: `REVENUE`
- Customer grouping: `CUSTOMER_SEGMENT` column on `SALES`
- No `CUSTOMERS` table exists

The system prompt includes explicit `NO TOTAL_AMOUNT` and `NO CUSTOMERS table` constraints.

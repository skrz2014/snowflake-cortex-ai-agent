# Changelog

## v1.1.0 — Production build (current)

### Streamlit app fixes vs v1 original

| # | Fix | Detail |
|---|---|---|
| 1 | Warehouse runtime only | No compute pool — trial compatible |
| 2 | SQL-based `SNOWFLAKE.CORTEX.COMPLETE()` | Python package import fails in SiS |
| 3 | No f-strings with backslashes | Python 3.11 SiS restriction |
| 4 | `st.form` replaces `st.chat_input`/`st.chat_message` | Not in SiS |
| 5 | `st.experimental_rerun()` replaces `st.rerun()` | Not in SiS |
| 6 | Correct schema: `REVENUE`, `CUSTOMER_SEGMENT` | v1 referenced `TOTAL_AMOUNT` / non-existent `CUSTOMERS` table |
| 7 | `CORTEX.SEARCH_PREVIEW()` replaces `!SEARCH` table function | Not in SiS runtime |
| 8 | `CONTENT` column in search results | v1 used `CHUNK` which does not exist |
| 9 | `hide_index=True` removed from `st.dataframe()` | Not in SiS Streamlit version |
| 10 | Default model: `mistral-large2` | `snowflake-arctic` deprecated April 28 2026 |
| 11 | SQL injection guard `is_safe_sql()` | Blocklist + prefix allowlist |
| 12 | Email via stored procedure | Direct `SYSTEM$SEND_EMAIL` with parameterised HTML fails in SiS |
| 13 | Branded UI | Header, chat bubbles, quick chips, governance tab |
| 14 | `@st.cache_data` on LLM + analytics queries | Deduplicates calls within TTL |
| 15 | `send_chat_email` defined before sidebar | `NameError` fix — Python top-to-bottom |

### SQL improvements

- Phase 8: `AGENT_ACCESS_HISTORY` view simplified (subquery join returned zero rows in practice)
- Phase 9: Archive-before-delete pattern (v1 used bare `DELETE`, destroying audit records)
- Phase 9: Added `GRANT EXECUTE ALERT/TASK ON ACCOUNT` (without this, RESUME is a silent no-op)
- Phase 14: Unique constraint on `AGENT_NAME`

## v1.0.0 — Original upload

- `ai_agent_v1__2_.sql` — SQL phases 1–15
- `ai_agent_with_gov_streamlit_app__1_.py` — initial app (pre-production fixes)

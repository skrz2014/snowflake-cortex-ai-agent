"""
Sales Intelligence Agent — Streamlit in Snowflake (SiS)
========================================================
Production build: all 15 SiS compatibility fixes applied.

Fix index:
  1.  Warehouse runtime only (no compute pool — trial compatible)
  2.  SQL-based SNOWFLAKE.CORTEX.COMPLETE() — Python import not available in SiS
  3.  No f-strings with backslashes (Python 3.11 SiS restriction)
  4.  st.form + st.text_input replace st.chat_input / st.chat_message (not in SiS)
  5.  st.experimental_rerun() replaces st.rerun() (not in SiS)
  6.  Correct schema: REVENUE / CUSTOMER_SEGMENT (not TOTAL_AMOUNT / CUSTOMERS table)
  7.  SNOWFLAKE.CORTEX.SEARCH_PREVIEW() replaces !SEARCH table function (not in SiS)
  8.  CONTENT column (not CHUNK) in Cortex Search results
  9.  hide_index=True removed from st.dataframe() calls (not in SiS Streamlit version)
 10.  Default model: mistral-large2 (snowflake-arctic deprecated Apr 28 2026)
 11.  SQL injection guard (blocklist + allowed-prefix allowlist)
 12.  Email export via SEND_CHAT_EMAIL stored procedure (not direct SYSTEM$SEND_EMAIL)
 13.  Branded UI: header banner, chat bubbles, quick-prompt chips, governance tab
 14.  @st.cache_data on LLM and analytics queries
 15.  send_chat_email defined BEFORE sidebar block (NameError fix — Python top-to-bottom)
"""

import streamlit as st
import json
import pandas as pd
from datetime import datetime
from snowflake.snowpark.context import get_active_session

session = get_active_session()

st.set_page_config(
    page_title="Sales Intelligence Agent",
    page_icon="🤖",
    layout="wide",
)

# ── CSS ───────────────────────────────────────────────────────────────────────
st.markdown("""
<style>
.block-container { padding-top: 1rem !important; padding-bottom: 0.5rem !important; }
section[data-testid="stSidebar"] > div:first-child { padding: 0.8rem 0.8rem 0.5rem; }
.agent-header {
    display: flex; align-items: center; gap: 12px;
    background: #0d1b2a; border-radius: 10px;
    padding: 12px 18px; margin-bottom: 16px;
}
.agent-logo {
    width: 36px; height: 36px; border-radius: 8px;
    background: #1565C0; display: flex;
    align-items: center; justify-content: center; flex-shrink: 0;
}
.agent-logo svg { width: 20px; height: 20px; fill: #fff; }
.agent-title { font-size: 16px; font-weight: 600; color: #fff; line-height: 1.2; }
.agent-sub   { font-size: 12px; color: #78909c; margin-top: 2px; }
.agent-badges { margin-left: auto; display: flex; gap: 6px; flex-wrap: wrap; justify-content: flex-end; }
.abadge { font-size: 11px; padding: 3px 10px; border-radius: 20px; font-weight: 500; border: 1px solid; }
.ab-active  { background:#1b3a1b; color:#66bb6a; border-color:#2e7d32; }
.ab-role    { background:#0a2540; color:#64b5f6; border-color:#1565C0; }
.ab-session { background:#1a1a2e; color:#9e9e9e; border-color:#333; }
.agent-id-card {
    background: #0a2540; border: 1px solid #1a3a5c;
    border-radius: 8px; padding: 10px 12px;
    font-size: 12px; line-height: 1.9; color: #90caf9;
}
.agent-id-card strong { color: #fff; font-size: 13px; display: block; margin-bottom: 2px; }
.agent-id-card code { background: rgba(255,255,255,0.08); border-radius: 4px; padding: 1px 5px; font-size: 11px; }
.msg-wrap-user  { display:flex; justify-content:flex-end; margin: 6px 0; }
.msg-wrap-agent { display:flex; justify-content:flex-start; margin: 6px 0; }
.bubble-user {
    background: #0a2540; color: #e3f2fd;
    border-radius: 14px 14px 4px 14px;
    padding: 9px 14px; font-size: 14px; line-height: 1.55;
    max-width: 78%; display: inline-block;
}
.bubble-agent {
    background: #f5f7fa; color: #1a1a1a;
    border: 1px solid rgba(0,0,0,0.07);
    border-radius: 4px 14px 14px 14px;
    padding: 9px 14px; font-size: 14px; line-height: 1.55;
    max-width: 82%; display: inline-block;
}
.msg-ts { font-size: 11px; color: #9e9e9e; padding: 2px 4px; }
.tag-sql    { display:inline-block; background:#e8f5e9; color:#2e7d32; font-size:11px; padding:2px 8px; border-radius:10px; font-weight:500; margin-left:6px; }
.tag-search { display:inline-block; background:#e3f2fd; color:#0d47a1; font-size:11px; padding:2px 8px; border-radius:10px; font-weight:500; margin-left:6px; }
.tag-block  { display:inline-block; background:#fff3e0; color:#e65100; font-size:11px; padding:2px 8px; border-radius:10px; font-weight:500; margin-left:6px; }
.expiry-ok   { color:#388e3c; font-size:12px; font-weight:500; margin:4px 0 0; }
.expiry-warn { color:#ef6c00; font-size:12px; font-weight:500; margin:4px 0 0; }
.expiry-crit { color:#c62828; font-size:12px; font-weight:500; margin:4px 0 0; }
</style>
""", unsafe_allow_html=True)

# ── Constants ─────────────────────────────────────────────────────────────────
SEARCH_SERVICE   = "AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH"
AGENT_ID         = "AGENT-001"
AGENT_NAME       = "Sales Intelligence Agent"
AGENT_VERSION    = "1.0.0"
MAX_SESSION_Q    = 100
ALLOWED_PREFIXES = ("SELECT", "WITH", "SHOW")
BANNED_KW = [
    "DROP", "DELETE", "INSERT", "UPDATE", "ALTER",
    "TRUNCATE", "GRANT", "REVOKE", "MERGE", "COPY", "EXECUTE"
]

# ── Session state initialisation ──────────────────────────────────────────────
for _k, _v in {
    "messages": [], "session_id": str(datetime.now().timestamp()),
    "query_count": 0, "flagged": 0,
}.items():
    if _k not in st.session_state:
        st.session_state[_k] = _v

# ── Header banner ─────────────────────────────────────────────────────────────
st.markdown(
    '<div class="agent-header">'
    '<div class="agent-logo"><svg viewBox="0 0 20 20"><circle cx="10" cy="10" r="7"/></svg></div>'
    '<div><div class="agent-title">Sales Intelligence Agent</div>'
    '<div class="agent-sub">Cortex LLM + Cortex Search | Trial account</div></div>'
    '<div class="agent-badges">'
    '<span class="abadge ab-active">Active</span>'
    '<span class="abadge ab-role">AGENT_EXECUTOR</span>'
    '<span class="abadge ab-session">Queries: ' + str(st.session_state.query_count) + '</span>'
    '</div></div>',
    unsafe_allow_html=True
)

# ── Email helper (FIX 15: defined BEFORE sidebar block) ───────────────────────
def send_chat_email(recipient, messages):
    """Delegate to SEND_CHAT_EMAIL stored procedure.
    Direct SYSTEM$SEND_EMAIL calls with parameterised HTML fail in SiS runtime.
    """
    if not messages:
        return "no_messages"
    ts_now = datetime.now().strftime("%Y-%m-%d %H:%M")
    rows_html = ""
    for m in messages:
        content_text = m["content"].replace("<", "&lt;").replace(">", "&gt;")
        ts = m.get("ts", "")
        if m["role"] == "user":
            rows_html += (
                '<tr><td style="padding:12px 0;border-bottom:1px solid #f0f0f0">'
                '<span style="background:#0a2540;color:#e3f2fd;border-radius:12px 12px 4px 12px;'
                'padding:8px 14px;display:inline-block;font-size:13px">' + content_text + '</span>'
                '<br><span style="font-size:11px;color:#9e9e9e">You - ' + ts + '</span>'
                '</td></tr>'
            )
        else:
            action = m.get("action", "")
            badge = ""
            if action == "sql":
                badge = (' <span style="background:#e8f5e9;color:#2e7d32;font-size:10px;'
                         'padding:2px 8px;border-radius:10px;font-weight:600">SQL</span>')
            elif action == "search":
                badge = (' <span style="background:#e3f2fd;color:#0d47a1;font-size:10px;'
                         'padding:2px 8px;border-radius:10px;font-weight:600">SEARCH</span>')
            sql_block = ""
            if "sql" in m:
                sql_block = (
                    '<div style="margin-top:8px;background:#0d1117;color:#c9d1d9;'
                    'border-radius:6px;padding:10px 14px;font-family:monospace;font-size:12px">'
                    + m["sql"].replace("<", "&lt;").replace(">", "&gt;") + '</div>'
                )
            results_block = ""
            if "results" in m and m["results"]:
                try:
                    df_r = pd.DataFrame(m["results"])
                    headers = "".join(
                        '<th style="background:#1565C0;color:#fff;padding:6px 10px;'
                        'font-size:11px;text-align:left">' + str(c) + '</th>'
                        for c in df_r.columns
                    )
                    body_rows = ""
                    for idx, row in df_r.head(20).iterrows():
                        bg = "#f9fafb" if idx % 2 == 0 else "#ffffff"
                        cells = "".join(
                            '<td style="padding:5px 10px;font-size:12px;'
                            'border-bottom:1px solid #e8e8e8;background:' + bg + '">'
                            + str(v) + '</td>'
                            for v in row.values
                        )
                        body_rows += '<tr>' + cells + '</tr>'
                    results_block = (
                        '<div style="margin-top:10px;border-radius:8px;overflow:hidden;'
                        'border:1px solid #e0e0e0"><table style="border-collapse:collapse;width:100%">'
                        '<thead><tr>' + headers + '</tr></thead>'
                        '<tbody>' + body_rows + '</tbody></table></div>'
                        '<span style="font-size:10px;color:#9e9e9e">' + str(len(df_r)) + ' rows</span>'
                    )
                except Exception:
                    pass
            rows_html += (
                '<tr><td style="padding:12px 0;border-bottom:1px solid #f0f0f0">'
                '<span style="background:#f5f7fa;border:1px solid #e0e0e0;'
                'border-radius:4px 12px 12px 12px;padding:8px 14px;display:inline-block;'
                'font-size:13px;max-width:90%">' + content_text + '</span>'
                + badge + '<br><span style="font-size:11px;color:#9e9e9e">Agent - ' + ts + '</span>'
                + sql_block + results_block + '</td></tr>'
            )
    html = (
        '<html><body style="font-family:Arial,sans-serif;max-width:720px;margin:0 auto;'
        'padding:24px;color:#1a1a1a;background:#ffffff">'
        '<div style="background:linear-gradient(135deg,#0d1b2a,#1565C0);border-radius:12px;'
        'padding:20px 24px;margin-bottom:24px">'
        '<div style="font-size:18px;font-weight:700;color:#fff">Sales Intelligence Report</div>'
        '<div style="font-size:12px;color:#90caf9;margin-top:4px">'
        'Generated ' + ts_now + ' | AGENT-001</div></div>'
        '<table width="100%" cellpadding="0" cellspacing="0">' + rows_html + '</table>'
        '<div style="margin-top:28px;padding-top:14px;border-top:2px solid #1565C0;'
        'font-size:11px;color:#78909c">'
        'Snowflake Cortex AI Agent | Confidential - Internal Use Only</div>'
        '</body></html>'
    )
    subject = "Sales Intelligence Report - " + datetime.now().strftime("%b %d, %Y %H:%M")
    try:
        result = session.sql(
            "CALL AI_AGENT_DB.AGENT.SEND_CHAT_EMAIL(?, ?, ?)",
            params=[recipient, subject, html]
        ).collect()
        return result[0][0] if result else "unknown"
    except Exception as e:
        return "error: " + str(e)


# ── Sidebar ───────────────────────────────────────────────────────────────────
with st.sidebar:
    st.markdown(
        '<div class="agent-id-card"><strong>' + AGENT_NAME + '</strong>'
        'ID: <code>' + AGENT_ID + '</code><br>'
        'Version: <code>' + AGENT_VERSION + '</code><br>'
        'Role: <code>AGENT_EXECUTOR</code><br>'
        'Scope: <code>CURATED</code> schema</div>',
        unsafe_allow_html=True
    )
    try:
        _exp = session.sql(
            "SELECT EXPIRATION_DATE, STATUS FROM AI_AGENT_DB.AUDIT.AGENT_REGISTRY "
            "WHERE AGENT_ID = '" + AGENT_ID + "' LIMIT 1"
        ).collect()
        if _exp:
            _days = (pd.to_datetime(_exp[0]["EXPIRATION_DATE"]) - pd.Timestamp.now()).days
            _css  = "expiry-crit" if _days < 3 else ("expiry-warn" if _days < 7 else "expiry-ok")
            st.markdown(
                '<p class="' + _css + '">Expires in ' + str(_days)
                + ' days | ' + _exp[0]["STATUS"] + '</p>',
                unsafe_allow_html=True
            )
    except Exception:
        pass

    st.divider()
    st.caption("AGENT MODE")
    agent_mode = st.radio(
        label="mode",
        options=["Full Agent (SQL + Search)", "SQL Analytics Only", "Knowledge Search Only"],
        label_visibility="collapsed"
    )

    st.divider()
    st.caption("LLM MODEL")
    # FIX 10: snowflake-arctic deprecated April 28 2026 — default changed to mistral-large2
    LLM_MODEL = st.selectbox(
        label="model",
        options=["mistral-large2", "llama3-70b", "mistral-7b"],
        index=0,
        label_visibility="collapsed"
    )

    st.divider()
    st.caption("SESSION")
    _c1, _c2 = st.columns(2)
    _c1.metric("Queries", st.session_state.query_count)
    _c2.metric("Flagged",  st.session_state.flagged)

    st.divider()
    # FIX 5: st.rerun() does not exist in SiS — use st.experimental_rerun()
    if st.button("Clear chat", use_container_width=True):
        st.session_state.messages    = []
        st.session_state.query_count = 0
        st.session_state.flagged     = 0
        st.experimental_rerun()

    st.divider()
    st.caption("EMAIL EXPORT")
    email_recipient = st.text_input("Recipient", value="your-email@example.com", key="email_addr")
    if st.button("Email chat results", use_container_width=True,
                 disabled=not st.session_state.messages):
        if not email_recipient or "@" not in email_recipient:
            st.error("Enter a valid email.")
        else:
            with st.spinner("Sending..."):
                _result = send_chat_email(email_recipient, st.session_state.messages)
            if _result in ("sent", "unknown"):
                st.success("Email sent to " + email_recipient)
            elif _result == "no_messages":
                st.warning("No messages to export.")
            else:
                st.error("Failed: " + _result)


# ── System prompt ─────────────────────────────────────────────────────────────
SYSTEM_PROMPT = """You are a Sales Intelligence Agent with access to a Snowflake database.

Available tables and their EXACT columns:

1. AI_AGENT_DB.CURATED.SALES
   - SALE_ID (NUMBER autoincrement)
   - PRODUCT_ID (NUMBER, FK to PRODUCTS)
   - CUSTOMER_SEGMENT (VARCHAR: Enterprise, Mid-Market, SMB)
   - REGION (VARCHAR: North America, EMEA, APAC, LATAM)
   - SALE_DATE (DATE)
   - QUANTITY (NUMBER)
   - REVENUE (NUMBER 12,2)
   - CREATED_AT (TIMESTAMP_NTZ)

2. AI_AGENT_DB.CURATED.PRODUCTS
   - PRODUCT_ID (NUMBER autoincrement)
   - PRODUCT_NAME (VARCHAR)
   - CATEGORY (VARCHAR)
   - PRICE (NUMBER 10,2)
   - REGION (VARCHAR)
   - LAUNCH_DATE (DATE)
   - STATUS (VARCHAR: ACTIVE/INACTIVE)
   - CREATED_AT (TIMESTAMP_NTZ)

Rules:
- Data/analytics question  -> respond ONLY: {"action":"sql","query":"<valid SELECT SQL>"}
- General/policy question  -> respond ONLY: {"action":"search","query":"<search terms>"}
- Conversational           -> respond ONLY: {"action":"chat","response":"<answer>"}
- Always use fully qualified table names (AI_AGENT_DB.CURATED.xxx).
- Use REVENUE for revenue amounts. NO TOTAL_AMOUNT column exists.
- Use CUSTOMER_SEGMENT for customer grouping. NO CUSTOMERS table exists.
- Only SELECT queries. Never generate DML or DDL.
- Join SALES to PRODUCTS on PRODUCT_ID when product details are needed."""


# ── Core functions ────────────────────────────────────────────────────────────
def is_safe_sql(sql_text):
    """FIX 11: Defense-in-depth SQL guard.
    AGENT_EXECUTOR has no write grants, but we validate independently
    to catch any prompt injection that crafts a DML statement.
    """
    clean = sql_text.strip().upper()
    if not any(clean.startswith(p) for p in ALLOWED_PREFIXES):
        return False
    return not any(kw in clean.split() for kw in BANNED_KW)


# FIX 2: 'from snowflake.cortex import Complete' fails in SiS warehouse runtime.
# SQL-based SNOWFLAKE.CORTEX.COMPLETE() works in SiS and Snowpark notebooks.
@st.cache_data(ttl=60, show_spinner=False)
def cortex_complete(prompt_text, model):
    escaped = prompt_text.replace("\\", "\\\\").replace("'", "\\'")
    sql     = "SELECT SNOWFLAKE.CORTEX.COMPLETE('" + model + "', '" + escaped + "') AS RESPONSE"
    result  = session.sql(sql).collect()
    return result[0]["RESPONSE"] if result else ""


@st.cache_data(ttl=300, show_spinner=False)
def run_analytics_query(sql_query):
    return session.sql(sql_query).to_pandas()


def generate_action(user_message):
    """Send last 6 turns as context + new message; return parsed action dict."""
    parts   = [m["role"] + ": " + m["content"] for m in st.session_state.messages[-6:]]
    history = "\n".join(parts)
    prompt  = (SYSTEM_PROMPT + "\n\nConversation:\n" + history
               + "\nuser: " + user_message + "\nassistant:")
    raw = cortex_complete(prompt, LLM_MODEL)
    try:
        start = raw.find("{")
        end   = raw.rfind("}") + 1
        if start >= 0 and end > start:
            return json.loads(raw[start:end])
    except json.JSONDecodeError:
        pass
    return {"action": "chat", "response": raw}


def search_knowledge(query):
    """FIX 7: !SEARCH table function not available in SiS.
    Use SNOWFLAKE.CORTEX.SEARCH_PREVIEW() via session.sql() instead.
    FIX 8: column is CONTENT, not CHUNK.
    """
    safe_q = query.replace("\\", "\\\\").replace("'", "\\'")
    params = '{"query":"' + safe_q + '","columns":["CONTENT","TITLE","DOC_ID"],"limit":3}'
    sql    = (
        "SELECT PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW('"
        + SEARCH_SERVICE + "','"
        + params.replace("'", "\\'") + "'))::STRING AS RESULTS"
    )
    try:
        result = session.sql(sql).collect()
        parsed = json.loads(result[0]["RESULTS"])
        rows   = [
            {"TITLE":   r.get("TITLE", ""),
             "CONTENT": r.get("CONTENT", ""),
             "DOC_ID":  r.get("DOC_ID", "")}
            for r in parsed.get("results", [])
        ]
        return pd.DataFrame(rows) if rows else pd.DataFrame()
    except Exception as e:
        return pd.DataFrame([{"TITLE": "Error", "CONTENT": str(e), "DOC_ID": ""}])


def summarize_results(user_prompt, data_str):
    p = (
        "Summarize concisely for the user who asked: '" + user_prompt
        + "'\n\nData:\n" + data_str + "\n\nAnswer in 1-2 sentences:"
    )
    return cortex_complete(p, LLM_MODEL)


def log_data_access(sql_query, row_count):
    """Populate DATA_ACCESS_LOG for every SQL query the agent executes."""
    try:
        tables    = []
        upper_sql = sql_query.upper()
        for tbl in ["AI_AGENT_DB.CURATED.SALES",
                    "AI_AGENT_DB.CURATED.PRODUCTS",
                    "AI_AGENT_DB.CURATED.KNOWLEDGE_BASE"]:
            if tbl in upper_sql:
                tables.append(tbl)
        for tbl in tables:
            session.sql(
                "INSERT INTO AI_AGENT_DB.AUDIT.DATA_ACCESS_LOG "
                "(AGENT_ID, SESSION_ID, TABLE_ACCESSED, ROW_COUNT_RETURNED, ACCESS_TYPE, PURPOSE) "
                "SELECT ?, CURRENT_SESSION(), ?, ?, 'SELECT', 'Agent query'",
                params=[AGENT_ID, tbl, row_count]
            ).collect()
    except Exception:
        pass


def log_interaction(user_msg, agent_response, status="SUCCESS"):
    try:
        session.sql(
            "INSERT INTO AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS "
            "(AGENT_ID, SESSION_ID, INVOKING_USER, INVOKING_ROLE, "
            "INTERACTION_TYPE, INPUT_SUMMARY, OUTPUT_SUMMARY, STATUS) "
            "SELECT ?, CURRENT_SESSION(), CURRENT_USER(), CURRENT_ROLE(), "
            "'CHAT', ?, ?, ?",
            params=[AGENT_ID, user_msg[:2000], str(agent_response)[:4000], status]
        ).collect()
    except Exception:
        pass


def add_message(role, content, **extra):
    msg = {"role": role, "content": content, "ts": datetime.now().strftime("%H:%M")}
    msg.update(extra)
    st.session_state.messages.append(msg)


# ── Tabs ──────────────────────────────────────────────────────────────────────
tab_chat, tab_gov = st.tabs(["Chat", "Governance dashboard"])

with tab_chat:
    # Quick-prompt chips
    QUICK_PROMPTS = [
        "Total revenue by region",
        "Top 5 products by quantity",
        "Enterprise vs SMB revenue",
        "Monthly trend for 2025",
        "Agent identity best practices",
    ]
    chip_cols    = st.columns(len(QUICK_PROMPTS))
    chip_clicked = None
    for _i, _qp in enumerate(QUICK_PROMPTS):
        if chip_cols[_i].button(_qp, key="chip_" + str(_i), use_container_width=True):
            chip_clicked = _qp

    st.divider()

    # Render conversation history
    for msg in st.session_state.messages:
        _ts = msg.get("ts", "")
        if msg["role"] == "user":
            st.markdown(
                '<div class="msg-wrap-user"><div class="bubble-user">'
                + msg["content"] + '</div></div>', unsafe_allow_html=True)
            st.markdown(
                '<div style="text-align:right"><span class="msg-ts">You - '
                + _ts + '</span></div>', unsafe_allow_html=True)
        else:
            st.markdown(
                '<div class="msg-wrap-agent"><div class="bubble-agent">'
                + msg["content"] + '</div></div>', unsafe_allow_html=True)
            if "sql" in msg:
                with st.expander("Generated SQL"):
                    st.code(msg["sql"], language="sql")
            if "results" in msg and msg["results"]:
                _df = pd.DataFrame(msg["results"])
                with st.expander("Query results — " + str(len(_df)) + " rows", expanded=True):
                    # FIX 9: hide_index=True is NOT supported in the SiS Streamlit version
                    st.dataframe(_df, use_container_width=True)
            if "sources" in msg:
                _src_df = pd.DataFrame(msg["sources"])
                with st.expander("Source documents"):
                    st.dataframe(_src_df[["TITLE", "DOC_ID"]], use_container_width=True)
            _action = msg.get("action", "")
            _tag    = ""
            if _action == "sql":
                _tag = ' <span class="tag-sql">SQL</span>'
            elif _action == "search":
                _tag = ' <span class="tag-search">Search</span>'
            elif _action == "blocked":
                _tag = ' <span class="tag-block">Blocked</span>'
            st.markdown(
                '<span class="msg-ts">Agent - ' + _ts + _tag + '</span>',
                unsafe_allow_html=True)

    st.divider()

    # FIX 4: st.chat_input / st.chat_message not available in SiS.
    # st.form with clear_on_submit=True is the correct pattern.
    with st.form(key="chat_form", clear_on_submit=True):
        _inp_col, _btn_col = st.columns([0.88, 0.12])
        with _inp_col:
            user_input = st.text_input(
                label="message",
                placeholder="Ask about sales, products, or company policies...",
                label_visibility="collapsed"
            )
        with _btn_col:
            submitted = st.form_submit_button("Send", use_container_width=True)

    prompt = chip_clicked or (user_input.strip() if submitted and user_input.strip() else None)

    if prompt:
        if st.session_state.query_count >= MAX_SESSION_Q:
            st.error("Session query limit reached. Clear the conversation to continue.")
            st.stop()

        add_message("user", prompt)
        st.session_state.query_count += 1

        with st.spinner("Thinking..."):
            if agent_mode == "Knowledge Search Only":
                parsed = {"action": "search", "query": prompt}
            elif agent_mode == "SQL Analytics Only":
                _sql_raw = cortex_complete(
                    SYSTEM_PROMPT + "\n\nuser: " + prompt + "\nassistant:", LLM_MODEL)
                try:
                    _j = json.loads(_sql_raw[_sql_raw.find("{"):_sql_raw.rfind("}")+1])
                    parsed = _j if _j.get("action") == "sql" else {"action": "sql", "query": _sql_raw}
                except Exception:
                    parsed = {"action": "sql", "query": _sql_raw}
            else:
                parsed = generate_action(prompt)

            action     = parsed.get("action", "chat")
            agent_text = ""
            extra      = {"action": action}
            status     = "SUCCESS"

            try:
                if action == "sql":
                    sql_query = parsed.get("query", "").strip()
                    extra["sql"] = sql_query
                    if not sql_query or not is_safe_sql(sql_query):
                        agent_text = ("I can only run SELECT queries. "
                                      "The generated statement was blocked for safety.")
                        st.session_state.flagged += 1
                        status = "BLOCKED"
                        extra["action"] = "blocked"
                    else:
                        df         = run_analytics_query(sql_query)
                        agent_text = summarize_results(prompt, df.head(20).to_string())
                        extra["results"] = df.head(50).to_dict(orient="records")
                        log_data_access(sql_query, len(df))

                elif action == "search":
                    search_query = parsed.get("query", prompt)
                    results_df   = search_knowledge(search_query)
                    if not results_df.empty and "CONTENT" in results_df.columns:
                        results_text = "\n\n".join(
                            str(r.get("TITLE", "")) + ": " + str(r.get("CONTENT", ""))
                            for _, r in results_df.iterrows()
                        )
                        agent_text       = summarize_results(prompt, results_text)
                        extra["sources"] = results_df.to_dict(orient="records")
                    else:
                        agent_text = "No relevant knowledge base articles found."

                else:
                    agent_text = parsed.get("response", "")
                    if not agent_text:
                        agent_text = cortex_complete(prompt, LLM_MODEL)

            except Exception as e:
                agent_text = "Agent error: " + str(e)
                status     = "ERROR"
                st.session_state.flagged += 1

        add_message("assistant", agent_text or "Done.", **extra)
        log_interaction(prompt, agent_text, status)
        st.experimental_rerun()   # FIX 5: st.rerun() does not exist in SiS


with tab_gov:
    st.subheader("Governance dashboard")

    try:
        _reg = session.sql(
            "SELECT AGENT_ID, AGENT_NAME, STATUS, EXPIRATION_DATE, AUTHORIZED_ROLE "
            "FROM AI_AGENT_DB.AUDIT.AGENT_REGISTRY "
            "WHERE AGENT_ID = '" + AGENT_ID + "' LIMIT 1"
        ).to_pandas()
        if not _reg.empty:
            _row  = _reg.iloc[0]
            _days = (pd.to_datetime(_row["EXPIRATION_DATE"]) - pd.Timestamp.now()).days
            g1, g2, g3, g4 = st.columns(4)
            g1.metric("Agent status",      _row["STATUS"])
            g2.metric("Authorized role",   _row["AUTHORIZED_ROLE"])
            g3.metric("Days to expiry",    _days)
            g4.metric("Flagged (session)", st.session_state.flagged)
        else:
            st.info("No registry entry found. Run Phase 5 SQL first.")
    except Exception as _e:
        st.info("Registry unavailable: " + str(_e))

    st.divider()
    col1, col2 = st.columns(2)

    with col1:
        st.markdown("#### Recent interactions")
        try:
            int_df = session.sql(
                "SELECT TO_CHAR(CREATED_AT,'HH24:MI') AS TIME, "
                "INTERACTION_TYPE AS TYPE, STATUS, LEFT(INPUT_SUMMARY, 55) AS QUERY "
                "FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS "
                "WHERE AGENT_ID = '" + AGENT_ID + "' "
                "ORDER BY CREATED_AT DESC LIMIT 20"
            ).to_pandas()
            st.dataframe(int_df, use_container_width=True)
        except Exception:
            st.info("No interactions logged yet.")

    with col2:
        st.markdown("#### Data access log")
        try:
            # FIX: 'ROWS' is a reserved keyword in Snowflake SQL — aliased as ROW_CNT
            acc_df = session.sql(
                "SELECT TO_CHAR(TIMESTAMP,'HH24:MI') AS TIME, "
                "TABLE_ACCESSED, ACCESS_TYPE, ROW_COUNT_RETURNED AS ROW_CNT "
                "FROM AI_AGENT_DB.AUDIT.DATA_ACCESS_LOG "
                "WHERE AGENT_ID = '" + AGENT_ID + "' "
                "ORDER BY TIMESTAMP DESC LIMIT 20"
            ).to_pandas()
            st.dataframe(acc_df, use_container_width=True)
        except Exception:
            st.info("No access log entries yet.")

    st.divider()
    st.markdown("#### Anomaly detection")
    try:
        anom_df = session.sql(
            "SELECT INPUT_SUMMARY, STATUS, CREATED_AT "
            "FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS "
            "WHERE STATUS IN ('FLAGGED','ERROR','BLOCKED') "
            "AND AGENT_ID = '" + AGENT_ID + "' "
            "ORDER BY CREATED_AT DESC LIMIT 10"
        ).to_pandas()
        if anom_df.empty:
            st.success("No anomalies detected in recent interactions.")
        else:
            st.warning(str(len(anom_df)) + " flagged event(s) found.")
            st.dataframe(anom_df, use_container_width=True)
    except Exception:
        st.info("Anomaly data unavailable.")

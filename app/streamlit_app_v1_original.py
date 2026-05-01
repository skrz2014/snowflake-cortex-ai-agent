import streamlit as st
import json
import pandas as pd
from snowflake.snowpark.context import get_active_session

session = get_active_session()

st.set_page_config(page_title="Sales Intelligence Agent", layout="wide")
st.title("Sales Intelligence Agent")
st.caption("Powered by Cortex LLM + Cortex Search | Trial Account Compatible")

SEARCH_SERVICE = "AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH"
LLM_MODEL = "mistral-large2"

if "messages" not in st.session_state:
    st.session_state.messages = []

with st.sidebar:
    st.header("Agent Configuration")
    agent_mode = st.radio("Mode", ["Full Agent (SQL + Search)", "SQL Analytics Only", "Knowledge Search Only"])
    st.divider()
    st.subheader("Agent Identity")
    st.code("AGENT-001: Sales Intelligence Agent\nRole: AGENT_EXECUTOR\nVersion: 1.0.0")
    st.divider()
    if st.button("Clear Chat"):
        st.session_state.messages = []
        st.rerun()

SYSTEM_PROMPT = """You are a Sales Intelligence Agent with access to a Snowflake database.
Available tables:
- AI_AGENT_DB.CURATED.SALES (SALE_ID, PRODUCT_ID, CUSTOMER_ID, SALE_DATE, QUANTITY, UNIT_PRICE, TOTAL_AMOUNT, REGION, CHANNEL)
- AI_AGENT_DB.CURATED.PRODUCTS (PRODUCT_ID, PRODUCT_NAME, CATEGORY, SUBCATEGORY, LIST_PRICE, COST)
- AI_AGENT_DB.CURATED.CUSTOMERS (CUSTOMER_ID, CUSTOMER_NAME, SEGMENT, REGION, SIGNUP_DATE)

Rules:
- If the user asks a data/analytics question, respond with ONLY a JSON block: {"action":"sql","query":"<valid SQL>"}
- If the user asks a general/policy question, respond with ONLY: {"action":"search","query":"<search terms>"}
- If the user asks something conversational, respond with ONLY: {"action":"chat","response":"<your answer>"}
- Always use fully qualified table names.
- Only SELECT queries are allowed. Never generate DML/DDL."""


def cortex_complete(prompt_text):
    escaped = prompt_text.replace("\\", "\\\\").replace("'", "\\'")
    sql = "SELECT SNOWFLAKE.CORTEX.COMPLETE('" + LLM_MODEL + "', '" + escaped + "') AS RESPONSE"
    result = session.sql(sql).collect()
    return result[0]["RESPONSE"] if result else ""


def generate_sql(user_message):
    parts = []
    for m in st.session_state.messages[-6:]:
        parts.append(m["role"] + ": " + m["content"])
    history = "\n".join(parts)
    prompt = SYSTEM_PROMPT + "\n\nConversation:\n" + history + "\nuser: " + user_message + "\nassistant:"
    response = cortex_complete(prompt)
    return response


def search_knowledge(query):
    safe_query = query.replace("'", "''")
    sql = (
        "SELECT CHUNK, TITLE, DOC_ID FROM TABLE("
        "AI_AGENT_DB.AGENT.KNOWLEDGE_SEARCH!SEARCH("
        "QUERY => '" + safe_query + "',"
        "COLUMNS => ['CHUNK', 'TITLE', 'DOC_ID'],"
        "LIMIT => 3))"
    )
    try:
        results = session.sql(sql).to_pandas()
        return results
    except Exception as e:
        return str(e)


def summarize_search_results(query, results_text):
    prompt = (
        "Based on the following knowledge base results, answer the user's question concisely.\n\n"
        "Question: " + query + "\n\n"
        "Knowledge Base Results:\n" + results_text + "\n\nAnswer:"
    )
    return cortex_complete(prompt)


def log_interaction(user_msg, agent_response, status="SUCCESS"):
    try:
        session.sql("""
            INSERT INTO AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
            (AGENT_ID, SESSION_ID, INVOKING_USER, INVOKING_ROLE, INTERACTION_TYPE,
             INPUT_SUMMARY, OUTPUT_SUMMARY, STATUS)
            SELECT 'AGENT-001', CURRENT_SESSION(), CURRENT_USER(), CURRENT_ROLE(),
                   'CHAT', ?, ?, ?
        """, params=[user_msg[:2000], str(agent_response)[:4000], status]).collect()
    except Exception:
        pass


for msg in st.session_state.messages:
    with st.chat_message(msg["role"]):
        st.markdown(msg["content"])
        if "sql" in msg:
            with st.expander("Generated SQL"):
                st.code(msg["sql"], language="sql")
        if "results" in msg:
            with st.expander("Query Results"):
                st.dataframe(pd.DataFrame(msg["results"]))

if prompt := st.chat_input("Ask about sales, products, or company policies..."):
    st.session_state.messages.append({"role": "user", "content": prompt})
    with st.chat_message("user"):
        st.markdown(prompt)

    with st.chat_message("assistant"):
        with st.spinner("Thinking..."):
            try:
                if agent_mode == "Knowledge Search Only":
                    action_override = "search"
                elif agent_mode == "SQL Analytics Only":
                    action_override = "sql"
                else:
                    action_override = None

                if action_override == "search":
                    raw_response = json.dumps({"action": "search", "query": prompt})
                elif action_override == "sql":
                    raw_response = generate_sql(prompt)
                else:
                    raw_response = generate_sql(prompt)

                try:
                    json_start = raw_response.find("{")
                    json_end = raw_response.rfind("}") + 1
                    if json_start >= 0 and json_end > json_start:
                        parsed = json.loads(raw_response[json_start:json_end])
                    else:
                        parsed = {"action": "chat", "response": raw_response}
                except json.JSONDecodeError:
                    parsed = {"action": "chat", "response": raw_response}

                action = parsed.get("action", "chat")
                agent_text = ""
                msg_data = {"role": "assistant", "content": ""}

                if action == "sql":
                    sql_query = parsed.get("query", "")
                    st.markdown("**Running analytics query...**")
                    with st.expander("Generated SQL", expanded=True):
                        st.code(sql_query, language="sql")
                    try:
                        df = session.sql(sql_query).to_pandas()
                        st.dataframe(df)
                        summary_prompt = "Summarize this data result concisely for the user who asked: '" + prompt + "'\n\nData:\n" + df.head(20).to_string()
                        agent_text = cortex_complete(summary_prompt)
                        st.markdown(agent_text)
                        msg_data["sql"] = sql_query
                        msg_data["results"] = df.head(50).to_dict()
                    except Exception as e:
                        agent_text = f"SQL execution error: {e}"
                        st.error(agent_text)

                elif action == "search":
                    search_query = parsed.get("query", prompt)
                    st.markdown("**Searching knowledge base...**")
                    results = search_knowledge(search_query)
                    if isinstance(results, pd.DataFrame) and not results.empty:
                        results_text = "\n\n".join([
                            "**" + str(row.get("TITLE", "N/A")) + "**: " + str(row.get("CHUNK", ""))
                            for _, row in results.iterrows()
                        ])
                        agent_text = summarize_search_results(prompt, results_text)
                        st.markdown(agent_text)
                        with st.expander("Source Documents"):
                            st.dataframe(results[["TITLE", "DOC_ID"]])
                    else:
                        agent_text = f"No results found. Raw response: {results}"
                        st.markdown(agent_text)

                else:
                    agent_text = parsed.get("response", raw_response)
                    st.markdown(agent_text)

                msg_data["content"] = agent_text or "Done."
                st.session_state.messages.append(msg_data)
                log_interaction(prompt, agent_text, "SUCCESS")

            except Exception as e:
                error_msg = f"Agent error: {str(e)}"
                st.error(error_msg)
                log_interaction(prompt, str(e), "ERROR")
                st.session_state.messages.append({"role": "assistant", "content": error_msg})

st.divider()
with st.expander("Governance Dashboard"):
    col1, col2 = st.columns(2)
    with col1:
        st.subheader("Agent Registry")
        try:
            reg_df = session.sql("SELECT AGENT_ID, AGENT_NAME, STATUS, EXPIRATION_DATE FROM AI_AGENT_DB.AUDIT.AGENT_REGISTRY").to_pandas()
            st.dataframe(reg_df)
        except Exception:
            st.info("Registry not available yet")
    with col2:
        st.subheader("Recent Interactions")
        try:
            int_df = session.sql("""
                SELECT INTERACTION_TYPE, STATUS, INPUT_SUMMARY, CREATED_AT
                FROM AI_AGENT_DB.AUDIT.AGENT_INTERACTIONS
                ORDER BY CREATED_AT DESC LIMIT 10
            """).to_pandas()
            st.dataframe(int_df)
        except Exception:
            st.info("No interactions logged yet")

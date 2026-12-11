import streamlit as st

import common
import db

common.setup("Ask ColdWatch", "💬")
user_id, role = common.require_login()

SUGGESTIONS = [
    "How long did the reference beef stay Excellent?",
    "Which gas sensor tracks spoilage best?",
    "Which batches will spoil soon?",
    "What is the TVC of batch B-0099?",
    "Which prediction method is more accurate?",
    "What is the capital of France?",
]
SCOPE_LOOK = {
    "IN_SCOPE": ("Answered from ColdWatch data", "#2e7d32"),
    "IN_SCOPE_NO_DATA": ("No record in ColdWatch", "#ef6c00"),
    "OFF_TOPIC": ("Not about ColdWatch - politely declined", "#78909c"),
    "GREETING": ("Hello", "#1565c0"),
}
WELCOME = ("Hello! I am the ColdWatch assistant. Ask me about beef batches, freshness classes, "
           "how long beef stays fresh, the gas sensors, alerts, the prediction methods or the "
           "quality of the loaded data. I answer only from ColdWatch's own views, and I tell you "
           "politely when a question is outside ColdWatch.")


def parse(text):
    reply = {"answer": text, "scope": "", "view": "-", "rows": ""}
    for line in text.splitlines():
        if line.startswith("Answer: "):
            reply["answer"] = line[len("Answer: "):]
        elif line.startswith("Scope: "):
            parts = [p.strip() for p in line[len("Scope: "):].split("|")]
            reply["scope"] = parts[0]
            for part in parts[1:]:
                if part.startswith("view: "):
                    reply["view"] = part[len("view: "):]
                if part.startswith("rows: "):
                    reply["rows"] = part[len("rows: "):]
    return reply


def show_reply(reply):
    if reply.get("error"):
        st.error(reply["answer"], icon="⛔")
        return
    st.markdown(reply["answer"])
    label, color = SCOPE_LOOK.get(reply["scope"], (reply["scope"], "#78909c"))
    source = f" &nbsp;·&nbsp; view <code>{common.esc(reply['view'])}</code>, {common.esc(reply['rows'])} rows" \
        if reply["view"] not in ("", "-") else ""
    st.markdown(common.badge(label, color) + f"<span style='color:#78909c;font-size:.8rem'>{source}</span>",
                unsafe_allow_html=True)


def ask(question):
    st.session_state.chat.append({"who": "user", "text": question})
    with st.chat_message("user", avatar="🧑"):
        st.markdown(question)
    with st.chat_message("assistant", avatar="🥩"):
        with st.spinner("Reading the ColdWatch views... (the local model can take up to a minute)"):
            ok, text = db.call("pkg_assistant.ask", [user_id, question])
        reply = parse(text) if ok else {"answer": text, "error": True}
        show_reply(reply)
    st.session_state.chat.append({"who": "assistant", "reply": reply})


common.hero("💬 Ask ColdWatch", "Ask in your own words. Answers come only from ColdWatch's data.")
st.sidebar.markdown("**Connected as** `AI_READER_PY` (read-only)")
st.sidebar.caption("Reads only the v_ai_* views. Model: gemma3:4b on Ollama (local, free).")
if st.sidebar.button("🧹 Clear conversation"):
    st.session_state.chat = []
    st.rerun()

if "chat" not in st.session_state:
    st.session_state.chat = []
with st.chat_message("assistant", avatar="🥩"):
    st.markdown(WELCOME)
for item in st.session_state.chat:
    if item["who"] == "user":
        with st.chat_message("user", avatar="🧑"):
            st.markdown(item["text"])
    else:
        with st.chat_message("assistant", avatar="🥩"):
            show_reply(item["reply"])

picked = None
if not st.session_state.chat:
    st.markdown("**Try one of these:**")
    columns = st.columns(3)
    for i, text in enumerate(SUGGESTIONS):
        if columns[i % 3].button(text, key=f"s{i}", width="stretch"):
            picked = text
typed = st.chat_input("Ask about batches, freshness, sensors, alerts, predictions...")
question = typed or picked
if question:
    ask(question)

with st.sidebar.expander("🕘 Recent questions (all users)"):
    log = db.query("SELECT asked_by, question, scope_label "
                   "FROM v_question_log ORDER BY query_id DESC FETCH FIRST 8 ROWS ONLY")
    for q in log.itertuples():
        label, color = SCOPE_LOOK.get(q.scope_label, (q.scope_label or "-", "#78909c"))
        st.markdown(f"**{common.esc(q.asked_by)}**: {common.esc(q.question)}<br>{common.badge(q.scope_label or '-', color)}",
                    unsafe_allow_html=True)
    common.caption_view("v_question_log")

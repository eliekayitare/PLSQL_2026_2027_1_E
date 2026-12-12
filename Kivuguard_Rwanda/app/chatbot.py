import streamlit as st

from services.ai_service import ask_ai


def render_chatbot():

    if "ai_messages" not in st.session_state:
        st.session_state.ai_messages = []

    if "ai_open" not in st.session_state:
        st.session_state.ai_open = False

    st.markdown("""
    <style>

    .st-key-kivu_ai_launcher {
        position: fixed;
        bottom: 25px;
        right: 25px;
        width: 65px;
        z-index: 999990;
    }

    .st-key-kivu_ai_launcher button {
        width: 60px;
        height: 60px;
        border-radius: 50%;
        background: #1677B8;
        color: white;
        font-size: 28px;
        border: none;
        box-shadow: 0 5px 20px rgba(0,0,0,0.25);
    }

    .st-key-kivu_ai_panel {
        position: fixed;
        bottom: 100px;
        right: 25px;
        width: min(400px, calc(100vw - 40px));
        max-height: 75vh;
        overflow-y: auto;
        background: #FFFFFF;
        color: #102B46;
        border: 1px solid #DCE5EF;
        border-radius: 18px;
        padding: 16px;
        box-shadow: 0 8px 35px rgba(0,0,0,0.20);
        z-index: 999991;
    }

    </style>
    """, unsafe_allow_html=True)

    with st.container(key="kivu_ai_launcher"):

        if st.button(
            "🤖",
            key="open_kivu_ai",
            help="Open KivuGuard AI"
        ):

            st.session_state.ai_open = (
                not st.session_state.ai_open
            )

            st.rerun()

    if not st.session_state.ai_open:
        return

    with st.container(key="kivu_ai_panel"):

        title, minimize, close = st.columns([5, 1, 1])

        with title:
            st.markdown("### 🤖 KivuGuard AI")

        with minimize:
            if st.button("−", key="minimize_ai"):
                st.session_state.ai_open = False
                st.rerun()

        with close:
            if st.button("×", key="close_ai"):
                st.session_state.ai_open = False
                st.rerun()

        st.caption("Lake Kivu Intelligence Assistant")

        st.divider()

        if st.button("Clear conversation", key="clear_ai"):
            st.session_state.ai_messages = []
            st.rerun()

        selected_question = None

        with st.container(height=220):

            if not st.session_state.ai_messages:

                with st.chat_message("assistant"):

                    st.write(
                        "Hello! I am KivuGuard AI. "
                        "How can I help you understand "
                        "Lake Kivu data today?"
                    )

                suggestions = [
                    "How many public records are stored?",
                    "Which prediction model is best?",
                    "How does methane change with depth?"
                ]

                for index, suggestion in enumerate(suggestions):

                    if st.button(
                        suggestion,
                        key=f"ai_suggestion_{index}",
                        width="stretch"
                    ):
                        selected_question = suggestion

            for message in st.session_state.ai_messages:

                with st.chat_message(message["role"]):
                    st.markdown(message["content"])

        with st.form("kivu_ai_form", clear_on_submit=True):

            question = st.text_input(
                "Ask KivuGuard AI",
                placeholder="Type your question...",
                label_visibility="collapsed",
                max_chars=1000
            )

            submitted = st.form_submit_button(
                "Send ➤",
                width="stretch"
            )

        if selected_question:
            question = selected_question
            submitted = True

        if submitted and question.strip():

            history = st.session_state.ai_messages.copy()

            st.session_state.ai_messages.append({
                "role": "user",
                "content": question
            })

            with st.spinner("KivuGuard AI is thinking..."):

                answer = ask_ai(
                    question=question,
                    connection=st.session_state.connection,
                    role=st.session_state.role,
                    history=history
                )

            st.session_state.ai_messages.append({
                "role": "assistant",
                "content": answer
            })

            st.rerun()

        st.caption(
            "AI answers may contain errors. "
            "Verify important information."
        )
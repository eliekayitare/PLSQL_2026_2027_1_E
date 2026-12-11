
import sys
import streamlit as st

from pathlib import Path

AI_DIR = Path(__file__).resolve().parents[1] / "05_AI"

sys.path.insert(0, str(AI_DIR))

from ai_engine import process_question


def show_ai_assistant(user):

    if user["role"] not in ("ADMIN", "EPIDEMIOLOGIST"):
        st.error("Unauthorized access.")
        return

    st.title("PHDS AI Intelligence Assistant")

    st.caption(
        "Powered by Oracle Database, Ollama and Qwen 2.5"
    )

    st.info(
        "Ask questions about historical disease records "
        "and PHDS database statistics."
    )

    st.subheader("Ask a Question")

    with st.form("ai_question_form"):

        question = st.text_area(
            "Your question",
            placeholder=(
                "How many malaria cases were "
                "recorded in Rwanda?"
            ),
            height=100
        )

        submitted = st.form_submit_button(
            "Ask PHDS AI",
            use_container_width=True
        )

    if submitted:

        if not question.strip():
            st.warning("Please enter a question.")
            return

        try:

            with st.spinner(
                "Retrieving Oracle data and generating answer..."
            ):

                answer, context = process_question(
                    question.strip()
                )

            st.subheader("AI Response")

            st.write(answer)

            st.subheader("Original Oracle Database Results")

            st.code(context, language="text")

            st.caption(
                "Use the original database results to verify "
                "AI-generated information."
            )

        except Exception:

            st.error(
                "Unable to generate an answer. "
                "Check the Oracle database and Ollama service."
            )

    st.divider()

    st.subheader("Example Questions")

    st.markdown("""
    - How many COVID-19 cases were reported in Rwanda?
    - How many malaria cases were recorded in Rwanda?
    - How many health facilities are registered?
    - How many diseases are registered in the system?
    - How many surveillance records are available?
    """)

    st.warning(
        "AI responses are for analytical and educational "
        "purposes, not clinical decision-making."
    )

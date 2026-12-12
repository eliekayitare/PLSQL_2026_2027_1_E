
import streamlit as st
import subprocess
import os
import pandas as pd

from ai_assistant import (
    select_view_for_question,
    generate_answer
)


st.set_page_config(
    page_title="NannyConnect Rwanda",
    page_icon="",
    layout="wide"
)


JAR_PATH = (
    r"C:\Users\user\Documents\sqldeveloper-26.2.0.186.2220-x64"
    r"\sqldeveloper\jdbc\lib\ojdbc11.jar"
)


ALLOWED_VIEWS = {
    "System Overview": "AI_SYSTEM_OVERVIEW",
    "Nanny Summary": "AI_NANNY_SUMMARY",
    "Job Summary": "AI_JOB_SUMMARY",
    "Application Summary": "AI_APPLICATION_SUMMARY",
    "Employment Summary": "AI_EMPLOYMENT_SUMMARY",
    "Monthly Recruitments": "AI_MONTHLY_RECRUITMENTS",
    "Service Summary": "AI_SERVICE_SUMMARY"
}


# --------------------------------------------------
# ORACLE DATABASE CONNECTION: READ-ONLY AI VIEWS
# --------------------------------------------------

def read_database_view(view_name):

    if view_name not in ALLOWED_VIEWS.values():
        raise ValueError(
            "This database view is not approved."
        )

    environment = os.environ.copy()

    environment["NANNY_AI_READER_DB_PASSWORD"] = (
        st.secrets["oracle"]["password"]
    )

    command = [
        "java",
        "-cp",
        os.path.dirname(os.path.abspath(__file__)) + ";" + JAR_PATH,
        "OracleConnectionTest",
        "VIEW",
        view_name
    ]

    result = subprocess.run(
        command,
        capture_output=True,
        text=True,
        env=environment,
        timeout=30
    )

    if result.returncode != 0:
        raise RuntimeError(
            result.stderr or result.stdout
        )

    lines = result.stdout.strip().splitlines()

    if not lines or not lines[0].startswith("VIEW: "):
        raise RuntimeError(
            result.stdout or
            "Unable to retrieve database information."
        )

    columns = [
        value.strip()
        for value in lines[1].split("|")
    ]

    records = [
        [value.strip() for value in line.split("|")]
        for line in lines[2:]
        if line.strip()
    ]

    return pd.DataFrame(
        records,
        columns=columns
    )


# --------------------------------------------------
# PL/SQL SYSTEM REPORT
# --------------------------------------------------

def run_system_report(admin_user_id):

    environment = os.environ.copy()

    environment["NANNY_WEBSITE_DB_PASSWORD"] = (
        st.secrets["website"]["password"]
    )

    command = [
        "java",
        "-cp",
        os.path.dirname(os.path.abspath(__file__)) + ";" + JAR_PATH,
        "OracleConnectionTest",
        "REPORT",
        str(admin_user_id)
    ]

    result = subprocess.run(
        command,
        capture_output=True,
        text=True,
        env=environment,
        timeout=30
    )

    if result.returncode != 0:

        error_message = (
            result.stderr.strip()
            or result.stdout.strip()
            or "Unknown Oracle database error."
        )

        raise RuntimeError(error_message)

    if not result.stdout.strip():

        raise RuntimeError(
            "The PL/SQL procedure returned no report."
        )

    return result.stdout


# --------------------------------------------------
# MONTHLY RECRUITMENT ANSWER
# --------------------------------------------------

def format_monthly_recruitment_answer(data):

    required_columns = [
        "RECRUITMENT_MONTH",
        "SUCCESSFUL_RECRUITMENTS"
    ]

    for column in required_columns:

        if column not in data.columns:

            raise ValueError(
                "The monthly recruitment view is missing "
                "a required column: " + column
            )

    monthly_data = data[required_columns].copy()

    monthly_data["RECRUITMENT_MONTH"] = pd.to_datetime(
        monthly_data["RECRUITMENT_MONTH"],
        format="%Y-%m",
        errors="raise"
    )

    monthly_data["SUCCESSFUL_RECRUITMENTS"] = pd.to_numeric(
        monthly_data["SUCCESSFUL_RECRUITMENTS"],
        errors="raise"
    )

    monthly_data = monthly_data.sort_values(
        "RECRUITMENT_MONTH"
    )

    answer_lines = [
        "Successful recruitments recorded in the database:"
    ]

    for _, record in monthly_data.iterrows():

        month_name = record["RECRUITMENT_MONTH"].strftime(
            "%B %Y"
        )

        recruitment_count = int(
            record["SUCCESSFUL_RECRUITMENTS"]
        )

        answer_lines.append(
            f"- {month_name}: {recruitment_count} "
            "successful recruitments."
        )

    answer_lines.append(
        "\nThese figures are taken directly from the "
        "AI_MONTHLY_RECRUITMENTS database view."
    )

    return "\n".join(answer_lines)


# --------------------------------------------------
# SYSTEM OVERVIEW METRICS
# --------------------------------------------------

def show_overview_metrics(data):

    columns = [
        ("TOTAL_USERS", "Total Users"),
        ("TOTAL_PARENTS", "Total Parents"),
        ("TOTAL_NANNIES", "Total Nannies"),
        ("TOTAL_JOBS", "Total Jobs"),
        ("TOTAL_APPLICATIONS", "Total Applications"),
        ("TOTAL_CONTRACTS", "Total Contracts")
    ]

    metric_columns = st.columns(3)

    for index, (column, label) in enumerate(columns):

        if column in data.columns:

            value = int(data.iloc[0][column])

            with metric_columns[index % 3]:

                st.metric(
                    label,
                    f"{value:,}"
                )


# --------------------------------------------------
# DATABASE CHARTS
# --------------------------------------------------

def show_chart(data, view_name):

    chart_configs = {

        "AI_JOB_SUMMARY": (
            "JOB_STATUS",
            "TOTAL_JOBS",
            "Job Status Distribution"
        ),

        "AI_APPLICATION_SUMMARY": (
            "APPLICATION_STATUS",
            "TOTAL_APPLICATIONS",
            "Application Status Distribution"
        ),

        "AI_EMPLOYMENT_SUMMARY": (
            "CONTRACT_STATUS",
            "TOTAL_CONTRACTS",
            "Employment Contract Distribution"
        ),

        "AI_NANNY_SUMMARY": (
            "PROFILE_STATUS",
            "TOTAL_NANNIES",
            "Nanny Profile Distribution"
        ),

        "AI_SERVICE_SUMMARY": (
            "SERVICE_NAME",
            "TOTAL_NANNIES",
            "Nannies by Service"
        )
    }

    if view_name == "AI_MONTHLY_RECRUITMENTS":

        chart_data = data.copy()

        chart_data["SUCCESSFUL_RECRUITMENTS"] = pd.to_numeric(
            chart_data["SUCCESSFUL_RECRUITMENTS"],
            errors="coerce"
        )

        chart_data["RECRUITMENT_MONTH"] = pd.to_datetime(
            chart_data["RECRUITMENT_MONTH"],
            format="%Y-%m"
        )

        chart_data = chart_data.sort_values(
            "RECRUITMENT_MONTH"
        )

        chart_data = chart_data.set_index(
            "RECRUITMENT_MONTH"
        )

        st.subheader(
            "Monthly Successful Recruitments"
        )

        st.line_chart(
            chart_data[["SUCCESSFUL_RECRUITMENTS"]]
        )

    elif view_name in chart_configs:

        category, value, chart_title = (
            chart_configs[view_name]
        )

        chart_data = data[
            [category, value]
        ].copy()

        chart_data[value] = pd.to_numeric(
            chart_data[value],
            errors="coerce"
        )

        chart_data = chart_data.groupby(
            category,
            as_index=True
        )[value].sum()

        st.subheader(chart_title)

        st.bar_chart(chart_data)


# --------------------------------------------------
# AI QUESTION ANSWERING
# --------------------------------------------------

def ask_nannyconnect(question):

    selected_view = select_view_for_question(
        question
    )

    if selected_view is None:

        st.warning(
            "I could not identify an approved database category "
            "for your question. Please ask about users, nannies, "
            "jobs, applications, contracts, recruitments or services."
        )

        return

    if selected_view not in ALLOWED_VIEWS.values():

        st.error(
            "The selected database view is not approved."
        )

        return

    try:

        with st.spinner(
            "Reading the approved Oracle database view..."
        ):

            data = read_database_view(
                selected_view
            )

        if data.empty:

            st.info(
                "The approved database view returned no records."
            )

            return

        if selected_view == "AI_MONTHLY_RECRUITMENTS":

            answer = format_monthly_recruitment_answer(
                data
            )

        else:

            clean_data = data.astype(object).where(
                pd.notna(data),
                None
            )

            database_records = clean_data.to_dict(
                orient="records"
            )

            with st.spinner(
                "Generating an answer using local Ollama AI..."
            ):

                answer = generate_answer(
                    question,
                    database_records
                )

        st.subheader(
            "NannyConnect AI Answer"
        )

        st.write(answer)

        st.caption(
            "Database source: " + selected_view
        )

        with st.expander(
            "View the actual database records used"
        ):

            st.dataframe(
                data,
                use_container_width=True,
                hide_index=True
            )

    except Exception as error:

        st.error(
            "Unable to answer your question."
        )

        st.error(str(error))


# --------------------------------------------------
# SIDEBAR
# --------------------------------------------------

with st.sidebar:

    st.title("NannyConnect Rwanda")

    st.write(
        "Nanny Recruitment Management System"
    )

    st.divider()

    selected_category = st.selectbox(
        "Choose information:",
        list(ALLOWED_VIEWS.keys())
    )

    st.divider()

    st.write("**Database connection**")

    st.success("Read-only access")

    st.caption(
        "Oracle Database | XEPDB1"
    )

    st.divider()

    st.write("**AI model**")

    st.success("Local Ollama model")

    st.caption("qwen2.5:3b")


# --------------------------------------------------
# MAIN WEBSITE
# --------------------------------------------------

st.title("NannyConnect Rwanda")

st.subheader(
    "Ask Your NannyConnect Database"
)

st.write(
    "Explore information about nanny recruitment, "
    "job postings, applications, employment and childcare services."
)

st.info(
    "The AI assistant retrieves information only from seven "
    "approved Oracle views using a read-only database account. "
    "It cannot modify database records."
)


# --------------------------------------------------
# NATURAL-LANGUAGE AI ASSISTANT
# --------------------------------------------------

st.divider()

st.header(
    "Ask a Question in Normal Words"
)

st.write(
    "Type a question about the information stored in NannyConnect."
)

with st.form("nannyconnect_question_form"):

    user_question = st.text_input(
        "Your question:",
        placeholder="Example: How many jobs are currently open?"
    )

    ask_button = st.form_submit_button(
        "Ask NannyConnect AI",
        type="primary"
    )

if ask_button:

    if not user_question.strip():

        st.warning(
            "Please enter a question."
        )

    else:

        ask_nannyconnect(
            user_question.strip()
        )


# --------------------------------------------------
# PL/SQL SYSTEM REPORT SECTION
# --------------------------------------------------

st.divider()

st.header(
    "PL/SQL System Report"
)

st.write(
    "Generate a formatted system report using the "
    "NannyConnect PL/SQL business-rules package."
)

st.info(
    "This report requires an active administrator account. "
    "Enter an administrator user ID for the demonstration."
)

with st.form("system_report_form"):

    admin_user_id = st.number_input(
        "Administrator User ID:",
        min_value=1,
        value=1901,
        step=1
    )

    report_button = st.form_submit_button(
        "Generate System Report",
        type="primary"
    )

if report_button:

    try:

        with st.spinner(
            "Executing the PL/SQL system report..."
        ):

            report = run_system_report(
                int(admin_user_id)
            )

        st.success(
            "PL/SQL system report generated successfully."
        )

        st.subheader(
            "NannyConnect System Report"
        )

        st.code(
            report,
            language="text"
        )

    except subprocess.TimeoutExpired:

        st.error(
            "Oracle operation timed out. "
            "Please try again."
        )

    except Exception as error:

        st.error(
            "PL/SQL system report failed."
        )

        error_text = str(error)

        if "ORACLE_ERROR_CODE:" in error_text:

            st.error(
                "Oracle error details:"
            )

            st.code(
                error_text,
                language="text"
            )

        else:

            st.code(
                error_text,
                language="text"
            )


# --------------------------------------------------
# DATABASE DASHBOARD
# --------------------------------------------------

st.divider()

st.header(
    "Database Information"
)

if st.button(
    "Retrieve Information",
    type="primary"
):

    try:

        selected_view = ALLOWED_VIEWS[
            selected_category
        ]

        with st.spinner(
            "Retrieving information from Oracle..."
        ):

            data = read_database_view(
                selected_view
            )

        st.success(
            "Database information retrieved successfully."
        )

        if selected_view == "AI_SYSTEM_OVERVIEW":

            st.subheader(
                "System Overview"
            )

            show_overview_metrics(data)

        else:

            if "TOTAL_NANNIES" in data.columns:

                total = pd.to_numeric(
                    data["TOTAL_NANNIES"],
                    errors="coerce"
                ).sum()

                st.metric(
                    "Total Nanny-Service Records",
                    f"{int(total):,}"
                )

            elif "TOTAL_JOBS" in data.columns:

                total = pd.to_numeric(
                    data["TOTAL_JOBS"],
                    errors="coerce"
                ).sum()

                st.metric(
                    "Total Jobs",
                    f"{int(total):,}"
                )

            elif "TOTAL_APPLICATIONS" in data.columns:

                total = pd.to_numeric(
                    data["TOTAL_APPLICATIONS"],
                    errors="coerce"
                ).sum()

                st.metric(
                    "Total Applications",
                    f"{int(total):,}"
                )

            elif "TOTAL_CONTRACTS" in data.columns:

                total = pd.to_numeric(
                    data["TOTAL_CONTRACTS"],
                    errors="coerce"
                ).sum()

                st.metric(
                    "Total Contracts",
                    f"{int(total):,}"
                )

            show_chart(
                data,
                selected_view
            )

        st.divider()

        st.subheader(
            "Detailed Database Results"
        )

        st.dataframe(
            data,
            use_container_width=True,
            hide_index=True
        )

        st.caption(
            "Source: " + selected_view
        )

    except Exception as error:

        st.error(
            "Unable to retrieve database information."
        )

        st.code(
            str(error),
            language="text"
        )


# --------------------------------------------------
# EXAMPLE QUESTIONS
# --------------------------------------------------

st.divider()

with st.expander(
    "Example questions you can ask"
):

    st.write(
        "How many users are registered?"
    )

    st.write(
        "How many nannies are approved?"
    )

    st.write(
        "How many jobs are currently open?"
    )

    st.write(
        "How many applications were accepted?"
    )

    st.write(
        "How many employment contracts are active?"
    )

    st.write(
        "How many successful recruitments occurred each month?"
    )

    st.write(
        "Which childcare services are available?"
    )


# --------------------------------------------------
# FOOTER
# --------------------------------------------------

st.divider()

st.caption(
    "NannyConnect Rwanda | Database-Driven Nanny Recruitment "
    "and Employment Management System"
)


# ============================================================
# RWANDA ELDERLY CARE AND BENEFITS MANAGEMENT SYSTEM
# REQUIREMENT 9 - OPTION A
# Professional Streamlit Web Application
# ============================================================

import streamlit as st
import oracledb
import pandas as pd
import json
import urllib.request
import urllib.error
import datetime

from question_logic import answer_question


# ============================================================
# 1. PAGE CONFIGURATION
# ============================================================

st.set_page_config(
    page_title="RECBMS | Elderly Care Management",
    page_icon="🏥",
    layout="wide",
    initial_sidebar_state="expanded"
)

OLLAMA_URL = "http://localhost:11434/api/chat"
OLLAMA_MODEL = "llama3.2:3b"

AI_VIEWS = [
    "RECBMS_USER.VW_AI_BENEFICIARY_SUMMARY",
    "RECBMS_USER.VW_AI_APPLICATION_SUMMARY",
    "RECBMS_USER.VW_AI_FINANCIAL_SUMMARY",
    "RECBMS_USER.VW_AI_FOOD_USAGE_SUMMARY",
    "RECBMS_USER.VW_AI_HEALTHCARE_SUMMARY",
    "RECBMS_USER.VW_AI_FOLLOWUP_SUMMARY",
    "RECBMS_USER.VW_AI_PROVIDER_SUMMARY",
    "RECBMS_USER.VW_AI_DEMAND_FORECAST"
]

DISPLAY_TABLES = [
    "BENEFICIARIES",
    "BENEFIT_APPLICATIONS",
    "BENEFIT_TYPES",
    "BENEFIT_PAYMENTS",
    "BENEFIT_USAGE",
    "HEALTHCARE_ASSISTANCE",
    "BENEFICIARY_FOLLOWUPS",
    "SERVICE_PROVIDERS"
]


# ============================================================
# 2. SESSION STATE
# ============================================================

if "chat_history" not in st.session_state:
    st.session_state.chat_history = []

if "authenticated_connection" not in st.session_state:
    st.session_state.authenticated_connection = None

if "logged_in_username" not in st.session_state:
    st.session_state.logged_in_username = None

if "logged_in_user_id" not in st.session_state:
    st.session_state.logged_in_user_id = None


# ============================================================
# 3. CUSTOM WEBSITE DESIGN
# ============================================================

st.markdown("""
<style>
    .stApp {
        background-color: #f5f7fb;
    }

    /* Sidebar */
    [data-testid="stSidebar"] {
        background-color: #102a43;
    }

    [data-testid="stSidebar"] * {
        color: #ffffff;
    }

    [data-testid="stSidebar"] [data-testid="stRadio"] label {
        color: #ffffff;
    }

    /* Main header */
    .main-header {
        background: linear-gradient(110deg, #102a43, #176b63);
        padding: 25px 30px;
        border-radius: 14px;
        color: white;
        margin-bottom: 25px;
    }

    .main-header h1 {
        color: white;
        margin-bottom: 5px;
    }

    .main-header p {
        color: #e0f2f1;
        margin-bottom: 0;
    }

    .section-caption {
        color: #526579;
        font-size: 15px;
    }

    /* Input fields: white background and dark readable text */
    div[data-baseweb="input"] input,
    div[data-baseweb="textarea"] textarea,
    div[data-baseweb="select"] > div {
        background-color: #ffffff !important;
        color: #172b4d !important;
        -webkit-text-fill-color: #172b4d !important;
        border-color: #b8c7d9 !important;
    }

    div[data-baseweb="input"] input::placeholder,
    div[data-baseweb="textarea"] textarea::placeholder {
        color: #64748b !important;
        -webkit-text-fill-color: #64748b !important;
    }

    /* Keep labels readable */
    [data-testid="stSidebar"] label {
        color: #ffffff !important;
    }

    [data-testid="stMain"] label {
        color: #263746 !important;
    }

    /* Dropdown text */
    div[data-baseweb="select"] span {
        color: #172b4d !important;
    }

    /* Metrics */
    div[data-testid="stMetric"] {
        background: white;
        padding: 17px;
        border-radius: 12px;
        border: 1px solid #e3e9ef;
    }

    /* Buttons */
    div.stButton > button[kind="primary"],
    div.stFormSubmitButton > button[kind="primary"] {
        background-color: #176b63;
        border-color: #176b63;
        color: white;
    }

    /* Expander */
    div[data-testid="stExpander"] {
        background-color: white;
        border-radius: 10px;
    }

    /* Error messages */
    [data-testid="stAlert"][data-baseweb="notification"] {
        background-color: #fee2e2 !important;
        border: 1px solid #fca5a5 !important;
        border-radius: 8px;
    }

    [data-testid="stAlert"] p {
        color: #991b1b !important;
    }
</style>
""", unsafe_allow_html=True)

# ============================================================
# 4. DATABASE CONNECTIONS
# ============================================================

def get_app_database_connection():
    """Connect using the RECBMS application account."""

    settings = st.secrets["app_oracle"]

    return oracledb.connect(
        user=settings["user"],
        password=settings["password"],
        host=settings["host"],
        port=int(settings["port"]),
        service_name=settings["service_name"]
    )


def get_ai_database_connection():
    """Connect using the separate read-only AI account."""

    settings = st.secrets["oracle"]

    return oracledb.connect(
        user=settings["user"],
        password=settings["password"],
        host=settings["host"],
        port=int(settings["port"]),
        service_name=settings["service_name"]
    )


def read_query(query, parameters=None):
    """Execute a read-only query and return a DataFrame."""

    connection = None
    cursor = None

    try:
        connection = get_app_database_connection()
        cursor = connection.cursor()
        cursor.execute(query, parameters or [])

        columns = [column[0] for column in cursor.description]
        rows = cursor.fetchall()

        return pd.DataFrame(rows, columns=columns)

    finally:
        if cursor is not None:
            cursor.close()
        if connection is not None:
            connection.close()


def get_dropdown_data(query, parameters=None):
    """Retrieve rows for form dropdowns."""

    connection = None
    cursor = None

    try:
        connection = get_app_database_connection()
        cursor = connection.cursor()
        cursor.execute(query, parameters or [])
        return cursor.fetchall()

    finally:
        if cursor is not None:
            cursor.close()
        if connection is not None:
            connection.close()


# ============================================================
# 5. LOGIN FOR PROTECTED DATABASE OPERATIONS
# ============================================================

def login_user(username, password):
    """Authenticate through the existing RECBMS authentication package."""

    connection = get_app_database_connection()
    cursor = connection.cursor()

    try:
        cursor.callproc(
            "RECBMS_AUTH_PKG.LOGIN_USER",
            [username, password]
        )

        user_id = cursor.callfunc(
            "RECBMS_AUTH_PKG.GET_CURRENT_USER_ID",
            oracledb.NUMBER
        )

        st.session_state.authenticated_connection = connection
        st.session_state.logged_in_username = username
        st.session_state.logged_in_user_id = int(user_id)

        return True

    except Exception:
        connection.close()
        raise

    finally:
        cursor.close()


def logout_user():
    """Log out and close the authenticated Oracle session."""

    connection = st.session_state.authenticated_connection

    if connection is not None:
        try:
            cursor = connection.cursor()
            cursor.callproc("RECBMS_AUTH_PKG.LOGOUT_USER")
            cursor.close()
        except Exception:
            pass

        try:
            connection.close()
        except Exception:
            pass

    st.session_state.authenticated_connection = None
    st.session_state.logged_in_username = None
    st.session_state.logged_in_user_id = None


def execute_business_procedure(
    procedure_name,
    parameters,
    has_output=False
):
    """
    Execute an existing PL/SQL business procedure
    through the authenticated Oracle session.
    """

    connection = st.session_state.authenticated_connection

    if connection is None:
        raise PermissionError(
            "Please log in before performing this database operation."
        )

    cursor = None

    try:
        cursor = connection.cursor()

        call_parameters = list(parameters)
        output_variable = None

        if has_output:
            output_variable = cursor.var(oracledb.NUMBER)
            call_parameters.append(output_variable)

        cursor.callproc(
            "RECBMS_BUSINESS_PKG." + procedure_name,
            call_parameters
        )

        generated_id = None

        if has_output:
            generated_id = output_variable.getvalue()

        connection.commit()

        return generated_id

    except Exception:
        connection.rollback()
        raise

    finally:
        if cursor is not None:
            cursor.close()


def show_operation_error(error):
    st.error("The operation could not be completed.")
    st.warning(
        "Please review the Oracle or PL/SQL error below."
    )
    st.code(str(error))


# ============================================================
# 6. OLLAMA AI EXPLANATION
# ============================================================

def ask_ollama(question, database_result):

    payload = {
        "model": OLLAMA_MODEL,
        "stream": False,
        "messages": [
            {
                "role": "system",
                "content": (
                    "You are the RECBMS assistant. Explain only the "
                    "verified database result supplied to you. "
                    "Do not invent numbers, dates, records, or facts. "
                    "If information is unavailable, say so clearly."
                )
            },
            {
                "role": "user",
                "content": (
                    f"Question: {question}\n\n"
                    f"Verified database result: {database_result}\n\n"
                    "Explain the result clearly and briefly."
                )
            }
        ],
        "options": {"temperature": 0.1}
    }

    request = urllib.request.Request(
        OLLAMA_URL,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST"
    )

    with urllib.request.urlopen(request, timeout=120) as response:
        response_data = json.loads(
            response.read().decode("utf-8")
        )

    result = response_data.get("message", {}).get("content", "")

    if not result.strip():
        raise ValueError("The AI returned an empty response.")

    return result.strip()


# ============================================================
# 7. COMMON PAGE HEADER
# ============================================================

def page_header(title, description):
    st.markdown(
        f"""
        <div class="main-header">
            <h1>{title}</h1>
            <p>{description}</p>
        </div>
        """,
        unsafe_allow_html=True
    )


def require_login_message():
    if st.session_state.authenticated_connection is None:
        st.warning(
            "Please log in from the sidebar to perform this operation. "
            "You can browse the other website pages without logging in."
        )
        return False
    return True


# ============================================================
# 8. DASHBOARD
# ============================================================

def show_dashboard():

    page_header(
        "Dashboard",
        "An overview of elderly care and benefits management in Rwanda."
    )

    tables = [
        ("Registered Beneficiaries", "BENEFICIARIES"),
        ("Benefit Applications", "BENEFIT_APPLICATIONS"),
        ("Benefit Types", "BENEFIT_TYPES"),
        ("Financial Payments", "BENEFIT_PAYMENTS"),
        ("Food Benefit Usage", "BENEFIT_USAGE"),
        ("Healthcare Assistance", "HEALTHCARE_ASSISTANCE"),
        ("Beneficiary Follow-ups", "BENEFICIARY_FOLLOWUPS"),
        ("Service Providers", "SERVICE_PROVIDERS")
    ]

    try:
        for start in range(0, len(tables), 4):
            columns = st.columns(4)

            for index, (label, table_name) in enumerate(
                tables[start:start + 4]
            ):
                result = read_query(
                    f"SELECT COUNT(*) AS TOTAL FROM {table_name}"
                )

                total = int(result.iloc[0]["TOTAL"])

                with columns[index]:
                    st.metric(label, f"{total:,}")

    except Exception as error:
        show_operation_error(error)

    st.divider()
    st.subheader("About RECBMS")

    st.write(
        "RECBMS supports the registration of eligible older people, "
        "benefit applications, financial assistance, food discounts, "
        "healthcare support, follow-ups and service-provider activities."
    )

    st.info(
        "The system's eligibility rule considers people aged 60 years "
        "and above. Social workers support beneficiary registration "
        "and assistance processes."
    )


# ============================================================
# 9. BENEFICIARY REGISTRATION
# ============================================================

def show_register_beneficiary():

    page_header(
        "Beneficiaries",
        "Register an eligible older person in the RECBMS system."
    )

    if not require_login_message():
        return

    with st.form("register_beneficiary_form"):

        national_id = st.text_input("National ID")
        first_name = st.text_input("First Name")
        last_name = st.text_input("Last Name")

        date_of_birth = st.date_input(
            "Date of Birth",
            value=datetime.date(1950, 1, 1),
            min_value=datetime.date(1900, 1, 1),
            max_value=datetime.date.today()
        )

        gender = st.selectbox("Gender", ["MALE", "FEMALE"])
        phone = st.text_input("Phone Number")

        province = st.text_input("Province")
        district = st.text_input("District")
        sector = st.text_input("Sector")
        cell_name = st.text_input("Cell")
        village = st.text_input("Village")

        submit = st.form_submit_button(
            "Register Beneficiary",
            type="primary"
        )

    if submit:
        try:
            beneficiary_id = execute_business_procedure(
                "REGISTER_BENEFICIARY",
                [
                    None,
                    national_id,
                    first_name,
                    last_name,
                    datetime.datetime.combine(
                        date_of_birth, datetime.time.min
                    ),
                    gender,
                    phone,
                    province,
                    district,
                    sector,
                    cell_name,
                    village
                ],
                has_output=True
            )

            st.success(
                f"Beneficiary registered successfully. ID: {beneficiary_id}"
            )

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 10. BENEFIT APPLICATIONS
# ============================================================

def show_submit_application():

    page_header(
        "Submit Benefit Application",
        "Submit a benefit request for a registered beneficiary."
    )

    if not require_login_message():
        return

    try:
        beneficiaries = get_dropdown_data(
            """
            SELECT BENEFICIARY_ID, FIRST_NAME, LAST_NAME
            FROM BENEFICIARIES
            WHERE BENEFICIARY_STATUS = 'ACTIVE'
            ORDER BY BENEFICIARY_ID
            """
        )

        benefit_types = get_dropdown_data(
            """
            SELECT BENEFIT_TYPE_ID, BENEFIT_NAME, BENEFIT_CATEGORY
            FROM BENEFIT_TYPES
            WHERE IS_ACTIVE = 'Y'
            ORDER BY BENEFIT_NAME
            """
        )

        if not beneficiaries or not benefit_types:
            st.warning(
                "Active beneficiaries and benefit types are required."
            )
            return

        beneficiary_options = {
            f"{r[0]} - {r[1]} {r[2]}": r[0]
            for r in beneficiaries
        }

        benefit_options = {
            f"{r[0]} - {r[1]} ({r[2]})": r[0]
            for r in benefit_types
        }

        with st.form("submit_application_form"):

            beneficiary = st.selectbox(
                "Beneficiary", list(beneficiary_options.keys())
            )

            benefit = st.selectbox(
                "Benefit Type", list(benefit_options.keys())
            )

            amount = st.number_input(
                "Amount Requested (RWF)",
                min_value=0.0,
                step=1000.0
            )

            reason = st.text_area("Application Reason")

            submit = st.form_submit_button(
                "Submit Application",
                type="primary"
            )

        if submit:
            application_id = execute_business_procedure(
                "SUBMIT_BENEFIT_APPLICATION",
                [
                    beneficiary_options[beneficiary],
                    benefit_options[benefit],
                    amount,
                    reason
                ],
                has_output=True
            )

            st.success(
                f"Application submitted successfully. ID: {application_id}"
            )

    except Exception as error:
        show_operation_error(error)


# ============================================================
# 11. APPLICATION DECISIONS
# ============================================================

def show_decide_application():

    page_header(
        "Application Decisions",
        "Approve or reject submitted benefit applications."
    )

    if not require_login_message():
        return

    with st.form("decide_application_form"):

        application_id = st.number_input(
            "Application ID", min_value=1, step=1
        )

        decision = st.selectbox(
            "Decision", ["APPROVED", "REJECTED"]
        )

        reason = st.text_area("Decision Reason")

        submit = st.form_submit_button(
            "Submit Decision",
            type="primary"
        )

    if submit:
        try:
            execute_business_procedure(
                "DECIDE_BENEFIT_APPLICATION",
                [int(application_id), decision, reason]
            )

            st.success("Application decision recorded successfully.")

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 12. BENEFIT TYPES
# ============================================================

def show_create_benefit_type():

    page_header(
        "Benefit Types",
        "Create and manage the benefit types offered by RECBMS."
    )

    if not require_login_message():
        return

    with st.form("create_benefit_type_form"):

        benefit_name = st.text_input("Benefit Name")

        category = st.selectbox(
            "Benefit Category",
            ["FINANCIAL", "FOOD", "HEALTHCARE"]
        )

        description = st.text_area("Description")

        submit = st.form_submit_button(
            "Create Benefit Type",
            type="primary"
        )

    if submit:
        try:
            benefit_type_id = execute_business_procedure(
                "CREATE_BENEFIT_TYPE",
                [benefit_name, category, description],
                has_output=True
            )

            st.success(
                f"Benefit type created successfully. ID: {benefit_type_id}"
            )

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 13. FINANCIAL PAYMENTS
# ============================================================

def show_process_payment():

    page_header(
        "Financial Payments",
        "Record payments for approved financial benefit applications."
    )

    if not require_login_message():
        return

    with st.form("process_payment_form"):

        application_id = st.number_input(
            "Application ID", min_value=1, step=1
        )

        beneficiary_id = st.number_input(
            "Beneficiary ID", min_value=1, step=1
        )

        amount = st.number_input(
            "Payment Amount (RWF)", min_value=0.0, step=1000.0
        )

        method = st.text_input("Payment Method")
        status = st.text_input("Payment Status", value="PAID")
        reference = st.text_input("Transaction Reference")

        submit = st.form_submit_button(
            "Process Payment",
            type="primary"
        )

    if submit:
        try:
            payment_id = execute_business_procedure(
                "PROCESS_BENEFIT_PAYMENT",
                [
                    int(application_id),
                    int(beneficiary_id),
                    amount,
                    method,
                    status,
                    reference
                ],
                has_output=True
            )

            st.success(f"Payment processed successfully. ID: {payment_id}")

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 14. FOOD BENEFITS
# ============================================================

def show_food_usage():

    page_header(
        "Food Benefits",
        "Record food benefit usage and discounts from food suppliers."
    )

    if not require_login_message():
        return

    with st.form("food_usage_form"):

        application_id = st.number_input(
            "Application ID", min_value=1, step=1
        )

        beneficiary_id = st.number_input(
            "Beneficiary ID", min_value=1, step=1
        )

        provider_id = st.number_input(
            "Food Supplier Provider ID", min_value=1, step=1
        )

        recorded_by = st.number_input(
            "Recorded By (System User ID)",
            min_value=1,
            step=1,
            value=st.session_state.logged_in_user_id
        )

        description = st.text_area("Benefit Description")

        discount = st.number_input(
            "Discount Amount (RWF)", min_value=0.0, step=500.0
        )

        usage_status = st.selectbox(
            "Usage Status", ["USED", "CANCELLED"]
        )

        reference = st.text_input("Transaction Reference")
        notes = st.text_area("Notes")

        submit = st.form_submit_button(
            "Record Food Usage",
            type="primary"
        )

    if submit:
        try:
            usage_id = execute_business_procedure(
                "RECORD_FOOD_BENEFIT_USAGE",
                [
                    int(application_id),
                    int(beneficiary_id),
                    int(provider_id),
                    int(recorded_by),
                    description,
                    discount,
                    usage_status,
                    reference,
                    notes
                ],
                has_output=True
            )

            st.success(f"Food usage recorded successfully. ID: {usage_id}")

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 15. HEALTHCARE ASSISTANCE
# ============================================================

def show_healthcare_assistance():

    page_header(
        "Healthcare Assistance",
        "Record healthcare services provided to older beneficiaries."
    )

    if not require_login_message():
        return

    with st.form("healthcare_assistance_form"):

        application_id = st.number_input(
            "Application ID", min_value=1, step=1
        )

        beneficiary_id = st.number_input(
            "Beneficiary ID", min_value=1, step=1
        )

        provider_id = st.number_input(
            "Healthcare Provider ID", min_value=1, step=1
        )

        handled_by = st.number_input(
            "Handled By (System User ID)",
            min_value=1,
            step=1,
            value=st.session_state.logged_in_user_id
        )

        assistance_date = st.date_input(
            "Assistance Date", value=datetime.date.today()
        )

        assistance_type = st.text_input("Assistance Type")
        description = st.text_area("Service Description")

        status = st.selectbox(
            "Assistance Status",
            ["SCHEDULED", "PROVIDED", "CANCELLED"]
        )

        notes = st.text_area("Notes")

        submit = st.form_submit_button(
            "Record Healthcare Assistance",
            type="primary"
        )

    if submit:
        try:
            assistance_id = execute_business_procedure(
                "RECORD_HEALTHCARE_ASSISTANCE",
                [
                    int(application_id),
                    int(beneficiary_id),
                    int(provider_id),
                    int(handled_by),
                    datetime.datetime.combine(
                        assistance_date, datetime.time.min
                    ),
                    assistance_type,
                    description,
                    status,
                    notes
                ],
                has_output=True
            )

            st.success(
                f"Healthcare assistance recorded. ID: {assistance_id}"
            )

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 16. BENEFICIARY FOLLOW-UPS
# ============================================================

def show_followup():

    page_header(
        "Beneficiary Follow-ups",
        "Record social worker follow-ups and support provided."
    )

    if not require_login_message():
        return

    with st.form("followup_form"):

        beneficiary_id = st.number_input(
            "Beneficiary ID", min_value=1, step=1
        )

        social_worker_id = st.number_input(
            "Social Worker User ID",
            min_value=1,
            step=1,
            value=st.session_state.logged_in_user_id
        )

        followup_date = st.date_input(
            "Follow-up Date", value=datetime.date.today()
        )

        followup_type = st.text_input("Follow-up Type")
        observations = st.text_area("Observations")
        support_provided = st.text_area("Support Provided")

        next_date = st.date_input(
            "Next Follow-up Date",
            value=datetime.date.today() + datetime.timedelta(days=30)
        )

        status = st.selectbox(
            "Follow-up Status",
            ["SCHEDULED", "COMPLETED", "CANCELLED"]
        )

        submit = st.form_submit_button(
            "Record Follow-up",
            type="primary"
        )

    if submit:
        try:
            followup_id = execute_business_procedure(
                "RECORD_BENEFICIARY_FOLLOWUP",
                [
                    int(beneficiary_id),
                    int(social_worker_id),
                    datetime.datetime.combine(
                        followup_date, datetime.time.min
                    ),
                    followup_type,
                    observations,
                    support_provided,
                    datetime.datetime.combine(
                        next_date, datetime.time.min
                    ),
                    status
                ],
                has_output=True
            )

            st.success(
                f"Follow-up recorded successfully. ID: {followup_id}"
            )

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 17. DATABASE RECORDS
# ============================================================

def show_database_records():

    page_header(
        "Database Records",
        "Browse records from the main RECBMS application tables."
    )

    selected_table = st.selectbox(
        "Select a database table", DISPLAY_TABLES
    )

    limit = st.selectbox(
        "Maximum records to display",
        [100, 250, 500, 1000]
    )

    if st.button("Load Records", type="primary"):

        try:
            data = read_query(
                f"SELECT * FROM {selected_table} "
                f"FETCH FIRST {int(limit)} ROWS ONLY"
            )

            st.success(f"Retrieved {len(data):,} records.")

            st.dataframe(
                data,
                hide_index=True,
                use_container_width=True
            )

        except Exception as error:
            show_operation_error(error)


# ============================================================
# 18. ANALYTICS - REQUIREMENT 7 CHARTS
# ============================================================

def show_analytics():

    page_header(
        "RECBMS Analytics",
        "Analytical charts showing beneficiary and benefit programme data."
    )

    st.info(
        "These charts reproduce the analytical results from "
        "Requirement 7 of the project."
    )

    # Chart 1: Applications by Status
    st.subheader("1. Benefit Applications by Status")

    status_data = pd.DataFrame({
        "Application Status": [
            "Approved", "Pending", "Rejected"
        ],
        "Total Applications": [7201, 2399, 1801]
    })

    st.bar_chart(
        status_data,
        x="Application Status",
        y="Total Applications"
    )

    st.dataframe(status_data, hide_index=True, use_container_width=True)

    st.divider()

    # Chart 2: Applications by Benefit Category
    st.subheader("2. Applications by Benefit Category")

    category_data = pd.DataFrame({
        "Benefit Category": [
            "Financial", "Healthcare", "Food"
        ],
        "Total Applications": [4001, 4000, 4000]
    })

    st.bar_chart(
        category_data,
        x="Benefit Category",
        y="Total Applications"
    )

    st.dataframe(category_data, hide_index=True, use_container_width=True)

    st.divider()

    # Chart 3: Beneficiaries by Age Group
    st.subheader("3. Registered Beneficiaries by Age Group")

    age_data = pd.DataFrame({
        "Age Group": ["60-69", "70-79", "80-89"],
        "Total Beneficiaries": [1673, 2029, 1300]
    })

    st.bar_chart(
        age_data,
        x="Age Group",
        y="Total Beneficiaries"
    )

    st.dataframe(age_data, hide_index=True, use_container_width=True)

    st.divider()

    # Chart 4: Approved Financial Allowances
    st.subheader("4. Approved Financial Allowances: Paid vs Unpaid")

    payment_data = pd.DataFrame({
        "Payment Category": ["Amount Paid", "Amount Unpaid"],
        "Amount (RWF)": [
            86832544.80,
            128734579.20
        ]
    })

    st.bar_chart(
        payment_data,
        x="Payment Category",
        y="Amount (RWF)"
    )

    st.dataframe(
        payment_data,
        hide_index=True,
        use_container_width=True
    )

    st.divider()

    # Chart 5: Applications by District
    st.subheader("5. Top 10 Districts by Number of Applications")

    district_data = pd.DataFrame({
        "District": [
            "Gasabo", "Bugesera", "Burera", "Gakenke",
            "Gatsibo", "Gicumbi", "Gisagara", "Huye",
            "Kamonyi", "Kayonza"
        ],
        "Total Applications": [
            405, 401, 401, 401, 401,
            401, 401, 401, 401, 401
        ]
    })

    st.bar_chart(
        district_data,
        x="District",
        y="Total Applications",
        horizontal=True
    )

    st.dataframe(
        district_data,
        hide_index=True,
        use_container_width=True
    )

    st.caption(
        "The chart values are the results reproduced from the "
        "project's Requirement 7 analytical notebook."
    )


# ============================================================
# 19. PREDICTIONS - REQUIREMENT 8
# ============================================================

def show_predictions():

    page_header(
        "Demand Predictions",
        "Historical application trends and the January 2027 forecast."
    )

    st.info(
        "The prediction results below reproduce the model evaluation "
        "and forecast developed in Requirement 8."
    )

    months = [
        "2024-11", "2024-12", "2025-01", "2025-02",
        "2025-03", "2025-04", "2025-05", "2025-06",
        "2025-07", "2025-08", "2025-09", "2025-10",
        "2025-11", "2025-12", "2026-01", "2026-02",
        "2026-03", "2026-04", "2026-05", "2026-06",
        "2026-07", "2026-08", "2026-09", "2026-10"
    ]

    applications = [
        442, 509, 508, 458, 508, 492,
        507, 494, 511, 510, 494, 510,
        494, 510, 511, 460, 511, 494,
        510, 494, 510, 510, 494, 511
    ]

    history_data = pd.DataFrame({
        "Month": months,
        "Applications": applications
    })

    st.subheader("Historical Monthly Applications")

    st.line_chart(
        history_data.set_index("Month")
    )

    with st.expander("View historical application data"):
        st.dataframe(
            history_data,
            hide_index=True,
            use_container_width=True
        )

    st.divider()

    st.subheader("Model Comparison")

    model_data = pd.DataFrame({
        "Prediction Model": [
            "3-Month Moving Average",
            "Linear Regression"
        ],
        "Mean Absolute Error (MAE)": [
            10.95,
            7.39
        ]
    })

    st.dataframe(
        model_data,
        hide_index=True,
        use_container_width=True
    )

    col1, col2 = st.columns(2)

    with col1:
        st.metric("Moving Average MAE", "10.95")

    with col2:
        st.metric("Linear Regression MAE", "7.39")

    st.success(
        "Linear Regression was selected because it produced "
        "the lower Mean Absolute Error."
    )

    st.divider()

    st.subheader("January 2027 Demand Forecast")

    col1, col2, col3 = st.columns(3)

    with col1:
        st.metric("Predicted Applications", "510")

    with col2:
        st.metric("Selected Model", "Linear Regression")

    with col3:
        st.metric("Model MAE", "7.39")

    st.write("**Training period:** November 2024 – October 2026")

    st.warning(
        "DEMAND ALERT: Approximately 510 benefit applications are "
        "predicted for January 2027. Administrators should plan staff "
        "workloads and prepare sufficient resources."
    )

    st.subheader("Stored Forecast Record")

    try:
        forecast = read_query(
            """
            SELECT
                FORECAST_MONTH,
                PREDICTED_APPLICATIONS,
                PREDICTION_METHOD,
                MAE,
                TRAINING_START_MONTH,
                TRAINING_END_MONTH,
                WARNING_MESSAGE,
                REVIEW_STATUS
            FROM SYSTEM_DEMAND_FORECASTS
            ORDER BY FORECAST_MONTH DESC
            FETCH FIRST 12 ROWS ONLY
            """
        )

        st.dataframe(
            forecast,
            hide_index=True,
            use_container_width=True
        )

    except Exception as error:
        st.caption(
            "The stored forecast table could not be displayed. "
            "The Requirement 8 model results above are still shown."
        )
        st.code(str(error))


# ============================================================
# 20. ASK YOUR SYSTEM - AI ASSISTANT
# ============================================================

def show_ask_your_system():

    page_header(
        "Ask Your System",
        "Ask questions about RECBMS using ordinary language."
    )

    st.info(
        "AI answers are based on verified information retrieved from "
        "the eight approved read-only Oracle views. The AI cannot "
        "modify database records."
    )

    st.markdown("#### Example questions")

    examples = [
        "How many beneficiaries are in Northern Province?",
        "How many benefit applications are pending?",
        "How many healthcare services have been provided?",
        "What is the predicted demand for January 2027?"
    ]

    for example in examples:
        st.caption("• " + example)

    with st.form("ask_recbms_form", clear_on_submit=True):

        user_question = st.text_input(
            "Your question",
            placeholder="Type your question about RECBMS..."
        )

        submit_question = st.form_submit_button(
            "Ask RECBMS",
            type="primary"
        )

    if submit_question:

        if not user_question.strip():
            st.warning("Please enter a question.")

        else:
            try:
                with st.spinner(
                    "Retrieving verified information from RECBMS..."
                ):
                    database_result = answer_question(
                        user_question.strip()
                    )

                unsupported_message = (
                    "Sorry, I cannot answer that question using "
                    "the available RECBMS information."
                )

                if isinstance(database_result, str) and (
                    database_result.startswith(unsupported_message)
                ):
                    st.warning(database_result)
                    ai_response = None

                else:
                    st.success("Database information retrieved.")

                    st.markdown("#### Verified Database Result")
                    st.write(database_result)

                    ai_response = None

                    try:
                        with st.spinner(
                            "Preparing the AI explanation..."
                        ):
                            ai_response = ask_ollama(
                                user_question.strip(),
                                database_result
                            )

                        st.markdown("#### AI Explanation")
                        st.write(ai_response)

                    except Exception as ai_error:
                        st.warning(
                            "The database result was retrieved, but "
                            "the Ollama explanation could not be generated."
                        )
                        st.code(str(ai_error))

                st.session_state.chat_history.append({
                    "question": user_question.strip(),
                    "database_result": database_result,
                    "ai_response": ai_response,
                    "date": datetime.datetime.now().strftime(
                        "%Y-%m-%d %H:%M:%S"
                    )
                })

            except Exception as error:
                st.error("The question could not be processed.")
                st.code(str(error))


# ============================================================
# 21. CHAT HISTORY
# ============================================================

def show_chat_history():

    page_header(
        "Chat History",
        "Review questions and answers from your current website session."
    )

    history = st.session_state.chat_history

    if not history:
        st.info(
            "No conversations yet. Visit Ask Your System to ask a question."
        )
        return

    st.metric("Questions Asked", len(history))

    if st.button("Clear Chat History"):
        st.session_state.chat_history = []
        st.rerun()

    st.divider()

    for index, item in enumerate(reversed(history), start=1):

        question_number = len(history) - index + 1

        with st.expander(
            f"Question {question_number}: {item['question']}"
        ):

            st.caption(
                "Date: " + item.get("date", "Not available")
            )

            st.markdown("**Verified Database Result**")
            st.write(item["database_result"])

            if item.get("ai_response"):
                st.markdown("**AI Explanation**")
                st.write(item["ai_response"])
            else:
                st.caption("No AI explanation was generated.")


# ============================================================
# 22. DATABASE CONNECTIONS
# ============================================================

def show_database_connections():

    page_header(
        "Database Connections",
        "Check the application and read-only AI database connections."
    )

    st.subheader("Application Database")

    if st.button("Test Application Database", type="primary"):

        connection = None

        try:
            connection = get_app_database_connection()

            cursor = connection.cursor()
            cursor.execute("SELECT 1 FROM DUAL")
            result = cursor.fetchone()[0]
            cursor.close()

            st.success(
                f"Application database connection successful. "
                f"Oracle test result: {result}"
            )

        except Exception as error:
            show_operation_error(error)

        finally:
            if connection is not None:
                connection.close()

    st.divider()

    st.subheader("Read-only AI Database")

    if st.button("Test AI Database and All Eight Views"):

        connection = None
        cursor = None

        try:
            connection = get_ai_database_connection()
            cursor = connection.cursor()

            st.success("AI database connection successful.")

            results = []

            for view_name in AI_VIEWS:

                cursor.execute(
                    f"SELECT COUNT(*) FROM {view_name}"
                )

                count = cursor.fetchone()[0]

                results.append({
                    "Approved AI View": view_name,
                    "Available Records": count,
                    "Status": "SUCCESS"
                })

            st.dataframe(
                pd.DataFrame(results),
                hide_index=True,
                use_container_width=True
            )

            st.success("All eight AI views were checked.")

        except Exception as error:
            show_operation_error(error)

        finally:
            if cursor is not None:
                cursor.close()

            if connection is not None:
                connection.close()

    st.divider()

    st.subheader("AI Security")

    st.write(
        "The AI database account is separate from the application "
        "account and is intended to read only from the eight approved "
        "AI views."
    )


# ============================================================
# 23. SIDEBAR AND NAVIGATION
# ============================================================

st.sidebar.markdown(
    """
    <div style="padding:12px 4px 18px 4px;">
        <h2 style="color:white; margin-bottom:0;">🏥 RECBMS</h2>
        <p style="color:#cbd5e1; font-size:12px;">
            Elderly Care Management
        </p>
    </div>
    """,
    unsafe_allow_html=True
)

st.sidebar.markdown("---")
st.sidebar.subheader("MAIN MENU")

navigation_pages = [
    "Dashboard",
    "Beneficiaries",
    "Benefit Applications",
    "Application Decisions",
    "Benefit Types",
    "Financial Payments",
    "Food Benefits",
    "Healthcare Assistance",
    "Follow-ups",
    "Database Records",
    "Analytics",
    "Predictions",
    "Ask Your System",
    "Chat History",
    "Database Connections"
]

selected_page = st.sidebar.radio(
    "Navigate to a page",
    navigation_pages,
    label_visibility="collapsed"
)

st.sidebar.markdown("---")
st.sidebar.subheader("DATABASE LOGIN")

if st.session_state.authenticated_connection is None:

    with st.sidebar.form("login_form"):

        username = st.text_input("Username")
        password = st.text_input("Password", type="password")

        login_submit = st.form_submit_button(
            "Login",
            use_container_width=True
        )

    if login_submit:

        try:
            login_user(username, password)
            st.sidebar.success("Login successful.")
            st.rerun()

        except Exception as error:
            st.sidebar.error("Login failed.")
            st.sidebar.code(str(error))

    st.sidebar.caption(
        "Login is only needed for protected database operations. "
        "You can browse the website without logging in."
    )

else:

    st.sidebar.success(
        "Logged in as " + str(st.session_state.logged_in_username)
    )

    if st.sidebar.button(
        "Logout",
        use_container_width=True
    ):
        logout_user()
        st.rerun()

st.sidebar.markdown("---")

st.sidebar.caption(
    "Rwanda Elderly Care and Benefits Management System"
)


# ============================================================
# 24. PAGE ROUTING
# ============================================================

if selected_page == "Dashboard":
    show_dashboard()

elif selected_page == "Beneficiaries":
    show_register_beneficiary()

elif selected_page == "Benefit Applications":
    show_submit_application()

elif selected_page == "Application Decisions":
    show_decide_application()

elif selected_page == "Benefit Types":
    show_create_benefit_type()

elif selected_page == "Financial Payments":
    show_process_payment()

elif selected_page == "Food Benefits":
    show_food_usage()

elif selected_page == "Healthcare Assistance":
    show_healthcare_assistance()

elif selected_page == "Follow-ups":
    show_followup()

elif selected_page == "Database Records":
    show_database_records()

elif selected_page == "Analytics":
    show_analytics()

elif selected_page == "Predictions":
    show_predictions()

elif selected_page == "Ask Your System":
    show_ask_your_system()

elif selected_page == "Chat History":
    show_chat_history()

elif selected_page == "Database Connections":
    show_database_connections()


# ============================================================
# END OF RECBMS WEBSITE
# ============================================================

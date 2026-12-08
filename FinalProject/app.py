import streamlit as st
import oracledb
import pandas as pd
import plotly.express as px
import requests

# --- PAGE CONFIGURATION ---
st.set_page_config(page_title="Rwanda Tariff Tracker", layout="wide", page_icon="🇷🇼")

# --- COACHPRO REFERENCE THEME CSS ---
st.markdown("""
    <style>
    @import url('https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&display=swap');

    html, body, .stApp, [data-testid="stAppViewContainer"] {
        background: linear-gradient(135deg, #d4f1f4 0%, #e6e6fa 50%, #ffffff 100%) !important;
        font-family: 'Inter', sans-serif !important;
        color: #1e293b !important;
    }
    [data-testid="stHeader"] { background: rgba(0,0,0,0) !important; }
    [data-testid="stSidebar"] {
        background: rgba(255, 255, 255, 0.6) !important;
        backdrop-filter: blur(15px);
        border-right: 1px solid rgba(255, 255, 255, 0.8);
        box-shadow: 2px 0 15px rgba(0,0,0,0.03);
    }
    [data-testid="stSidebar"] * { color: #334155 !important; }
    h1, h2, h3 { color: #0f172a !important; font-weight: 700; }
    [data-testid="stMetric"] {
        background: #ffffff !important;
        padding: 20px !important;
        border-radius: 20px !important;
        box-shadow: 0 10px 25px rgba(0,0,0,0.05) !important;
        border: 1px solid rgba(255,255,255,0.5) !important;
    }
    [data-testid="stMetricValue"] { color: #0f172a !important; font-size: 2rem !important; font-weight: 700; }
    [data-testid="stMetricLabel"] { color: #64748b !important; font-weight: 500; }
    .stButton>button {
        background: #14b8a6 !important;
        color: white !important;
        border-radius: 10px !important;
        border: none !important;
        padding: 10px 24px !important;
        font-weight: 600 !important;
        box-shadow: 0 4px 10px rgba(20, 184, 166, 0.3) !important;
        transition: all 0.3s ease !important;
    }
    .stButton>button:hover { background: #0d9488 !important; transform: translateY(-2px); }
    div[data-testid="stForm"] {
        background: #ffffff !important;
        padding: 25px !important;
        border-radius: 20px !important;
        box-shadow: 0 10px 25px rgba(0,0,0,0.05) !important;
        border: none !important;
    }
    .stTextInput input, .stNumberInput input {
        color: #1e293b !important;
        background-color: #f8fafc !important;
        border-radius: 10px !important;
        border: 1px solid #e2e8f0 !important;
    }
    .stDataFrame {
        border-radius: 15px !important;
        overflow: hidden !important;
        box-shadow: 0 10px 25px rgba(0,0,0,0.05) !important;
        border: none !important;
    }
    </style>
""", unsafe_allow_html=True)

# --- DATABASE CONNECTION ---
def get_db_connection():
    return oracledb.connect(user="tariff_app", password="Tariff_2026", dsn="127.0.0.1:1521/XEPDB1")

# --- LOGIN FUNCTION ---
def authenticate(username, password):
    conn = None
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT r.role_name, u.status FROM app_users u JOIN roles r ON r.role_id = u.role_id WHERE u.username = :1", [username])
        row = cursor.fetchone()
        if row:
            role, status = row
            if status == 'ACTIVE': return role
        return None
    except Exception as e:
        print(f"Login DB Error: {e}")
        return None
    finally:
        if conn: conn.close()

# --- REGISTER FUNCTION ---
def register_user(username, role):
    conn = None
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        role_id_map = {"TRADER": 1, "ANALYST": 2, "ADMIN": 3}
        cursor.execute("""
            INSERT INTO app_users (username, full_name, role_id, status) 
            VALUES (:1, :2, :3, 'ACTIVE')
        """, [username, username, role_id_map[role]])
        conn.commit()
        return True
    except Exception as e:
        print(f"Register Error: {e}")
        return False
    finally:
        if conn: conn.close()

# --- AI FUNCTION ---
def ask_ai(user_question):
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        cursor.execute("SELECT COUNT(*) FROM tariff_rates")
        total_tariffs = cursor.fetchone()[0]
        conn.close()
        context = f"You are an AI for the Rwanda Tariff Tracker. Data: {total_tariffs} records."
        url = "http://localhost:11434/api/generate"
        payload = {"model": "llama3", "prompt": f"{context}\n\nUser Question: {user_question}", "stream": False}
        response = requests.post(url, json=payload)
        return response.json()['response']
    except Exception as e:
        return f"AI Error: {e}"

if 'logged_in' not in st.session_state:
    st.session_state['logged_in'] = False

# --- LOGIN / REGISTER PAGE ---
if not st.session_state['logged_in']:
    st.title("🇷🇼 Rwanda Import Tariff Tracker")
    
    tab1, tab2 = st.tabs(["🔐 Login", "📝 Register"])
    
    with tab1:
        st.subheader("Please log in to view the system")
        col1, col2, col3 = st.columns([1, 2, 1])
        with col2:
            with st.form("login_form"):
                username = st.text_input("Username (e.g., admin_linda)")
                password = st.text_input("Password", type="password")
                if st.form_submit_button("Login", use_container_width=True):
                    role = authenticate(username, password)
                    if role:
                        st.session_state['logged_in'] = True
                        st.session_state['username'] = username
                        st.session_state['role'] = role
                        st.rerun()
                    else:
                        st.error("Access Denied: User inactive or not found.")

    with tab2:
        st.subheader("Create a New Account")
        col1, col2, col3 = st.columns([1, 2, 1])
        with col2:
            with st.form("register_form", clear_on_submit=True):
                new_username = st.text_input("Choose a Username")
                new_password = st.text_input("Choose a Password (ignored in demo)", type="password")
                new_role = st.selectbox("Select Role", ["TRADER", "ANALYST", "ADMIN"])
                if st.form_submit_button("Register", use_container_width=True):
                    if new_username:
                        success = register_user(new_username, new_role)
                        if success:
                            st.success(f"✅ Account created for {new_username}! You can now log in.")
                        else:
                            st.error("Username already exists or database error.")
                    else:
                        st.error("Please enter a username.")

# --- DASHBOARD PAGE ---
else:
    with st.sidebar:
        st.title(f"Welcome, {st.session_state['username']}")
        st.write(f"Role: **{st.session_state['role']}**")
        st.write("---")
        st.subheader("🤖 Ask the AI")
        user_q = st.text_input("Example: What are the top tariffs?")
        if st.button("Ask"):
            with st.spinner("Thinking..."):
                st.success(ask_ai(user_q))
        st.write("---")
        if st.button("Logout"):
            st.session_state['logged_in'] = False
            st.rerun()

    st.title(f"📊 {st.session_state['role']} Dashboard")
    
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        
        cursor.execute("SELECT COUNT(*) FROM tariff_rates")
        total_tariffs = cursor.fetchone()[0]
        cursor.execute("SELECT ROUND(AVG(ad_valorem_rate), 2) FROM tariff_rates WHERE ad_valorem_rate > 0")
        avg_rate = cursor.fetchone()[0]

        col1, col2, col3 = st.columns(3)
        col1.metric("Total Products", "20,683")
        col2.metric("Tariff Records", f"{total_tariffs:,}")
        col3.metric("Average Applied Rate", f"{avg_rate}%")
        st.write("---")
        
        # --- TRADER VIEW ---
        if st.session_state['role'] == 'TRADER':
            col_form, col_table = st.columns([1, 1])
            
            with col_form:
                st.subheader("➕ Submit a New Tariff")
                
                # Fetch valid products and partners for the dropdowns
                cursor.execute("SELECT product_code, description FROM products FETCH FIRST 20 ROWS ONLY")
                prods = cursor.fetchall()
                prod_options = {f"{p[0]} - {p[1][:30]}...": p[0] for p in prods}
                
                cursor.execute("SELECT partner_code, partner_name FROM partners FETCH FIRST 10 ROWS ONLY")
                partners = cursor.fetchall()
                partner_options = {f"{p[0]} - {p[1]}": p[0] for p in partners}
                
                with st.form("tariff_form", clear_on_submit=True):
                    selected_prod = st.selectbox("Select Product", list(prod_options.keys()))
                    selected_partner = st.selectbox("Select Partner", list(partner_options.keys()))
                    rate = st.number_input("Applied Rate (%)", min_value=0.0, max_value=100.0, value=15.0)
                    submit = st.form_submit_button("Submit Tariff")
                    
                    if submit:
                        try:
                            real_prod_code = prod_options[selected_prod]
                            real_partner_code = partner_options[selected_partner]
                            
                            cursor.execute("""
                                INSERT INTO tariff_rates (product_code, partner_code, measure_code, tariff_year, ad_valorem_rate)
                                VALUES (:1, :2, '002', 2024, :3)
                            """, [real_prod_code, real_partner_code, rate])
                            conn.commit()
                            st.success(f"✅ Submitted: {real_prod_code} at {rate}%")
                            st.rerun()
                        except Exception as e:
                            st.error(f"Failed to submit: {e}")

            with col_table:
                st.subheader("📋 My Recent Submissions")
                cursor.execute("""
                    SELECT product_code, partner_code, tariff_year, ad_valorem_rate
                    FROM tariff_rates
                    WHERE tariff_year = 2024 AND measure_code = '002'
                    ORDER BY tariff_id DESC FETCH FIRST 5 ROWS ONLY
                """)
                df_my_submissions = pd.DataFrame(cursor.fetchall(), columns=['Product', 'Partner', 'Year', 'Rate'])
                if not df_my_submissions.empty:
                    st.dataframe(df_my_submissions, use_container_width=True)
                else:
                    st.info("No submissions yet. Use the form to add one.")

        # --- ANALYST & ADMIN VIEW ---
        elif st.session_state['role'] in ('ANALYST', 'ADMIN'):
            st.subheader("Visual Analysis")
            
            chart_layout = dict(
                paper_bgcolor='rgba(0,0,0,0)', plot_bgcolor='rgba(0,0,0,0)',
                font=dict(color='#0f172a'), title_font=dict(color='#0f172a', size=18),
                xaxis=dict(title_font=dict(color='#0f172a'), tickfont=dict(color='#475569')),
                yaxis=dict(title_font=dict(color='#0f172a'), tickfont=dict(color='#475569'))
            )
            
            row1_col1, row1_col2 = st.columns(2)
            with row1_col1:
                cursor.execute("SELECT tariff_year, ROUND(AVG(ad_valorem_rate), 2) as avg_rate FROM tariff_rates WHERE ad_valorem_rate > 0 AND tariff_year < 2030 GROUP BY tariff_year ORDER BY tariff_year")
                df_years = pd.DataFrame(cursor.fetchall(), columns=['Year', 'Avg Rate'])
                fig1 = px.line(df_years, x='Year', y='Avg Rate', markers=True, title="Average Tariff by Year")
                fig1.update_traces(line=dict(color='#14b8a6', width=4), marker=dict(color='#0f766e', size=10))
                fig1.update_layout(**chart_layout)
                st.plotly_chart(fig1, use_container_width=True)
                
            with row1_col2:
                cursor.execute("""
                    SELECT pa.partner_name, COUNT(tr.tariff_id) as count
                    FROM tariff_rates tr 
                    JOIN partners pa ON pa.partner_code = tr.partner_code
                    GROUP BY pa.partner_name 
                    ORDER BY count DESC FETCH FIRST 5 ROWS ONLY
                """)
                df_pie = pd.DataFrame(cursor.fetchall(), columns=['Partner', 'Count'])
                fig2 = px.pie(df_pie, names='Partner', values='Count', title="Share of Tariff Records by Partner", hole=0.4)
                fig2.update_traces(marker=dict(colors=['#14b8a6', '#0f766e', '#99f6e4', '#5eead4', '#ccfbf1']))
                fig2.update_layout(**chart_layout)
                st.plotly_chart(fig2, use_container_width=True)

            row2_col1, row2_col2 = st.columns(2)
            with row2_col1:
                cursor.execute("SELECT pa.partner_name, ROUND(AVG(tr.ad_valorem_rate), 2) as avg_rate FROM tariff_rates tr JOIN partners pa ON pa.partner_code = tr.partner_code WHERE tr.ad_valorem_rate > 0 GROUP BY pa.partner_name ORDER BY avg_rate DESC FETCH FIRST 5 ROWS ONLY")
                df_partners = pd.DataFrame(cursor.fetchall(), columns=['Partner', 'Avg Rate'])
                fig3 = px.bar(df_partners, x='Partner', y='Avg Rate', title="Top 5 Partners by Avg Tariff")
                fig3.update_traces(marker_color='#14b8a6')
                fig3.update_layout(**chart_layout)
                st.plotly_chart(fig3, use_container_width=True)
                
            with row2_col2:
                cursor.execute("SELECT ad_valorem_rate, tariff_year FROM tariff_rates WHERE ad_valorem_rate > 0 FETCH FIRST 500 ROWS ONLY")
                df_scatter = pd.DataFrame(cursor.fetchall(), columns=['Rate', 'Year'])
                fig4 = px.scatter(df_scatter, x='Year', y='Rate', title="Tariff Rate Distribution", opacity=0.5)
                fig4.update_traces(marker=dict(color='#99f6e4', size=8, line=dict(width=1, color='#0f766e')))
                fig4.update_layout(**chart_layout)
                st.plotly_chart(fig4, use_container_width=True)

            st.write("---")
            st.subheader("Top 10 Highest Tariffs")
            cursor.execute("SELECT CONVERT(p.description, 'AL32UTF8', 'WE8MSWIN1252') as description, tr.ad_valorem_rate, pa.partner_name FROM tariff_rates tr JOIN products p ON p.product_code = tr.product_code JOIN partners pa ON pa.partner_code = tr.partner_code WHERE tr.ad_valorem_rate > 0 ORDER BY tr.ad_valorem_rate DESC FETCH FIRST 10 ROWS ONLY")
            df_tariffs = pd.DataFrame(cursor.fetchall(), columns=['Description', 'Rate', 'Partner'])
            st.dataframe(df_tariffs, use_container_width=True, height=300)

            st.write("---")
            st.subheader("2024 Predictions")
            try:
                cursor.execute("SELECT product_code, predicted_rate, target_year, method FROM tariff_predictions FETCH FIRST 10 ROWS ONLY")
                df_preds = pd.DataFrame(cursor.fetchall(), columns=['Product Code', 'Predicted Rate', 'Target Year', 'Method'])
                st.dataframe(df_preds, use_container_width=True, height=300)
            except Exception as e:
                st.info(f"Predictions table not ready. Error: {e}")

            # --- ADMIN ONLY: USER MANAGEMENT & AUDIT ---
            if st.session_state['role'] == 'ADMIN':
                st.write("---")
                st.subheader("👥 Admin: Manage Users")
                
                # Display the live user list
                cursor.execute("""
                    SELECT u.user_id, u.username, r.role_name, u.status 
                    FROM app_users u 
                    JOIN roles r ON r.role_id = u.role_id
                    ORDER BY u.user_id
                """)
                df_users = pd.DataFrame(cursor.fetchall(), columns=['ID', 'Username', 'Role', 'Status'])
                st.dataframe(df_users, use_container_width=True, height=200)

                col_add, col_del = st.columns(2)
                
                with col_add:
                    st.write("**Add New User**")
                    with st.form("add_user_form", clear_on_submit=True):
                        new_user = st.text_input("Username")
                        new_pass = st.text_input("Password (ignored in demo)", type="password")
                        new_role = st.selectbox("Role", ["TRADER", "ANALYST", "ADMIN"])
                        add_submit = st.form_submit_button("Add User")
                        
                        if add_submit:
                            try:
                                role_id_map = {"TRADER": 1, "ANALYST": 2, "ADMIN": 3}
                                cursor.execute("""
                                    INSERT INTO app_users (username, full_name, role_id, status) 
                                    VALUES (:1, :2, :3, 'ACTIVE')
                                """, [new_user, new_user, role_id_map[new_role]])
                                conn.commit()
                                st.success(f"User {new_user} added as {new_role}!")
                                st.rerun()
                            except Exception as e:
                                st.error(f"Error: {e}")
                                
                with col_del:
                    st.write("**Delete User**")
                    with st.form("del_user_form", clear_on_submit=True):
                        del_user = st.text_input("Username to Delete")
                        del_submit = st.form_submit_button("Delete User")
                        
                        if del_submit:
                            try:
                                cursor.execute("DELETE FROM app_users WHERE username = :1", [del_user])
                                conn.commit()
                                st.success(f"User {del_user} deleted!")
                                st.rerun()
                            except Exception as e:
                                st.error(f"Error: {e}")
                                
                st.write("---")
                st.subheader("🛡️ Admin: System Audit Log")
                cursor.execute("SELECT changed_at, changed_by, action, table_name FROM audit_log ORDER BY changed_at DESC FETCH FIRST 10 ROWS ONLY")
                df_audit = pd.DataFrame(cursor.fetchall(), columns=['Date', 'User', 'Action', 'Table'])
                st.dataframe(df_audit, use_container_width=True)

        conn.close()
            
    except Exception as e:
        st.error(f"Failed to load data from Oracle. Error: {e}")
import streamlit as st
import oracledb
import pandas as pd
import plotly.express as px
import requests

# --- PAGE CONFIGURATION ---
st.set_page_config(page_title="Rwanda Tariff Tracker", layout="wide", page_icon="🇷🇼")

# --- DATABASE CONNECTION ---
def get_db_connection():
    return oracledb.connect(
        user="tariff_app",
        password="Tariff_2026",
        dsn="127.0.0.1:1521/XEPDB1"
    )
# --- LOGIN FUNCTION ---
def authenticate(username, password):
    conn = None
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        cursor.execute("""
            SELECT r.role_name, u.status 
            FROM app_users u
            JOIN roles r ON r.role_id = u.role_id
            WHERE u.username = :1
        """, [username])
        row = cursor.fetchone()
        if row:
            role, status = row
            if status == 'ACTIVE':
                return role
        return None
    except Exception as e:
        print(f"Login DB Error: {e}")
        return None
    finally:
        if conn:
            conn.close()

# --- AI FUNCTION (OLLAMA) ---
def ask_ai(user_question):
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        
        cursor.execute("SELECT COUNT(*) FROM tariff_rates")
        total_tariffs = cursor.fetchone()[0]
        
        conn.close()

        context = f"""
        You are an AI assistant for the Rwanda Import Tariff Tracker. 
        You answer questions based ONLY on the following data:
        - Total Tariff Records: {total_tariffs}
        
        If the user asks a question that cannot be answered with this data, say "I don't have enough data to answer that."
        """
        
        url = "http://localhost:11434/api/generate"
        payload = {
            "model": "llama3",
            "prompt": f"{context}\n\nUser Question: {user_question}",
            "stream": False
        }
        response = requests.post(url, json=payload)
        result = response.json()
        return result['response']
        
    except Exception as e:
        return f"AI Error: Make sure Ollama is running. Details: {e}"

# --- SESSION STATE ---
if 'logged_in' not in st.session_state:
    st.session_state['logged_in'] = False

# --- LOGIN PAGE ---
if not st.session_state['logged_in']:
    st.title("🇷🇼 Rwanda Import Tariff Tracker")
    st.subheader("Please log in to view the system")
    
    col1, col2, col3 = st.columns([1, 2, 1])
    with col2:
        username = st.text_input("Username (e.g., admin_linda, trader_john)")
        password = st.text_input("Password (any password works)", type="password")
        
        if st.button("Login", use_container_width=True):
            role = authenticate(username, password)
            if role:
                st.session_state['logged_in'] = True
                st.session_state['username'] = username
                st.session_state['role'] = role
                st.rerun()
            else:
                st.error("Access Denied: User inactive or not found.")

# --- DASHBOARD PAGE ---
else:
    with st.sidebar:
        st.title(f"Welcome, {st.session_state['username']}")
        st.write(f"Role: **{st.session_state['role']}**")
        st.write("---")
        
        st.subheader("🤖 Ask the AI")
        st.write("Ask a question about the tariff data.")
        user_q = st.text_input("Example: What are the top tariffs?")
        if st.button("Ask"):
            with st.spinner("Thinking..."):
                answer = ask_ai(user_q)
                st.success(answer)
                
        st.write("---")
        if st.button("Logout"):
            st.session_state['logged_in'] = False
            st.rerun()

    st.title("📊 Tariff Dashboard")
    
       # Load Data
        # Load Data
        # Load Data
    try:
        conn = get_db_connection()
        cursor = conn.cursor()
        
        # 0. Get real stats for the cards
        cursor.execute("SELECT COUNT(*) FROM tariff_rates")
        total_tariffs = cursor.fetchone()[0]
        
        cursor.execute("SELECT ROUND(AVG(ad_valorem_rate), 2) FROM tariff_rates WHERE ad_valorem_rate > 0")
        avg_rate = cursor.fetchone()[0]

        # 1. Top Tariffs Table
        # We use CONVERT to force Oracle to translate the text to UTF8
        query_tariffs = """
        SELECT CONVERT(p.description, 'AL32UTF8', 'WE8MSWIN1252') as description, 
               tr.ad_valorem_rate, 
               CONVERT(pa.partner_name, 'AL32UTF8', 'WE8MSWIN1252') as partner_name, 
               tr.tariff_year
        FROM tariff_rates tr
        JOIN products p ON p.product_code = tr.product_code
        JOIN partners pa ON pa.partner_code = tr.partner_code
        WHERE tr.ad_valorem_rate > 0
        ORDER BY tr.ad_valorem_rate DESC
        FETCH FIRST 10 ROWS ONLY
        """
        cursor.execute(query_tariffs)
        rows_tariffs = cursor.fetchall()
        cols_tariffs = [col[0] for col in cursor.description]
        df_tariffs = pd.DataFrame(rows_tariffs, columns=cols_tariffs)

        # 2. Chart Data: Average Tariff by Year
        query_years = """
        SELECT tariff_year, ROUND(AVG(ad_valorem_rate), 2) as avg_rate
        FROM tariff_rates
        WHERE ad_valorem_rate > 0
        GROUP BY tariff_year
        ORDER BY tariff_year
        """
        cursor.execute(query_years)
        rows_years = cursor.fetchall()
        cols_years = [col[0] for col in cursor.description]
        df_years = pd.DataFrame(rows_years, columns=cols_years)

        conn.close()

        # --- DISPLAY DASHBOARD ---
        st.subheader("Summary Statistics")
        col1, col2, col3 = st.columns(3)
        col1.metric("Total Products", "20,683")
        col2.metric("Tariff Records", f"{total_tariffs:,}")
        col3.metric("Average Applied Rate", f"{avg_rate}%")

        st.write("---")
        
        col_chart, col_table = st.columns([1, 1])
        
        with col_chart:
            st.subheader("Average Tariff Rate by Year")
            fig = px.line(df_years, x='TARIFF_YEAR', y='AVG_RATE', markers=True, title="Trend of Tariffs")
            st.plotly_chart(fig, use_container_width=True)
            
        with col_table:
            st.subheader("Top 10 Highest Tariffs")
            st.dataframe(df_tariffs, use_container_width=True, height=350)
            
    except Exception as e:
        st.error(f"Failed to load data from Oracle. Error: {e}")
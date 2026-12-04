"""
AgriFin Streamlit Frontend
RBAC: Farmer | Market Officer | System Admin
All DB calls go through db_connector.py (stored procedures + views only)
"""
import streamlit as st
import pandas as pd
import plotly.express as px
import oracledb
from datetime import date
import db_connector as db

st.set_page_config(page_title="AgriFin", page_icon="🌾", layout="wide")

# ── Session helpers ───────────────────────────────────────────────────────────
def login(username, password):
    user = db.authenticate(username, password)
    if user:
        st.session_state.user = user
        st.session_state.farmer_id = db.get_farmer_id_for_user(user["user_id"])
    return user


def logout():
    st.session_state.clear()


def ora_error(e: oracledb.DatabaseError) -> str:
    """Extract ORA-XXXXX message for display."""
    error_obj, = e.args
    return error_obj.message.split("\n")[0]


# ── Login page ────────────────────────────────────────────────────────────────
def page_login():
    st.title("🌾 AgriFin — Agricultural Finance Platform")
    st.subheader("Sign In")
    with st.form("login_form"):
        username = st.text_input("Username")
        password = st.text_input("Password", type="password")
        submitted = st.form_submit_button("Login")
    if submitted:
        if not username or not password:
            st.error("Enter username and password.")
            return
        user = login(username, password)
        if user:
            st.success(f"Welcome, {user['username']} ({user['role']})")
            st.rerun()
        else:
            st.error("Invalid credentials or account inactive.")


# ── Farmer dashboard ──────────────────────────────────────────────────────────
def page_farmer():
    user = st.session_state.user
    farmer_id = st.session_state.get("farmer_id")
    st.title(f"🌱 Farmer Dashboard — {user['username']}")

    if not farmer_id:
        st.error("No farmer profile linked to this account.")
        return

    score = db.get_farmer_credit_score(farmer_id)
    col1, col2 = st.columns(2)
    col1.metric("Credit Score", f"{score} / 100")
    col2.metric("Farmer ID", farmer_id)

    tab1, tab2, tab3 = st.tabs(["Submit Harvest", "My Harvests", "My Loans"])

    # ── Submit harvest ────────────────────────────────────────────────────────
    with tab1:
        st.subheader("Submit New Harvest")
        with st.form("harvest_form"):
            market    = st.text_input("Market Name")
            commodity = st.text_input("Commodity (e.g. Maize)")
            qty       = st.number_input("Quantity (kg)", min_value=0.01, step=0.01)
            price     = st.number_input("Price per kg (RWF)", min_value=0.01, step=0.01)
            h_date    = st.date_input("Harvest Date", value=date.today())
            submitted = st.form_submit_button("Submit Harvest")

        if submitted:
            try:
                db.submit_harvest(farmer_id, market, commodity, qty, price, h_date)
                st.success("✅ Harvest submitted successfully.")
            except oracledb.DatabaseError as e:
                st.error(f"❌ {ora_error(e)}")

    # ── My harvests ───────────────────────────────────────────────────────────
    with tab2:
        st.subheader("My Harvests")
        rows = db.get_farmer_harvests(farmer_id)
        if rows:
            df = pd.DataFrame(rows)
            st.dataframe(df, use_container_width=True)
        else:
            st.info("No harvests found.")

    # ── My loans ──────────────────────────────────────────────────────────────
    with tab3:
        st.subheader("Apply for Loan")
        harvests = db.get_farmer_harvests(farmer_id)
        verified = [h for h in harvests if h["status"] == "VERIFIED"]

        if verified:
            options = {f"#{h['harvest_id']} — {h['commodity']} ({h['quantity_kg']} kg)": h["harvest_id"]
                       for h in verified}
            with st.form("loan_form"):
                sel      = st.selectbox("Select Verified Harvest", list(options.keys()))
                amount   = st.number_input("Loan Amount (RWF)", min_value=1.0, step=100.0)
                months   = st.slider("Term (months)", 1, 24, 6)
                sub_loan = st.form_submit_button("Apply for Loan")
            if sub_loan:
                try:
                    db.apply_loan(farmer_id, options[sel], amount, months)
                    st.success("✅ Loan application submitted. Interest rate auto-calculated by Oracle.")
                except oracledb.DatabaseError as e:
                    st.error(f"❌ {ora_error(e)}")
        else:
            st.info("You need at least one VERIFIED harvest to apply for a loan.")

        st.subheader("Loan History")
        loans = db.get_farmer_loans(farmer_id)
        if loans:
            st.dataframe(pd.DataFrame(loans), use_container_width=True)


# ── Market Officer dashboard ──────────────────────────────────────────────────
def page_officer():
    user = st.session_state.user
    st.title(f"📋 Market Officer Dashboard — {user['username']}")

    tab1, tab2 = st.tabs(["Pending Harvest Review", "Price Deviation Alerts"])

    with tab1:
        st.subheader("Harvests Awaiting Verification")
        rows = db.get_pending_harvests()
        if not rows:
            st.success("No pending harvests.")
            return

        df = pd.DataFrame(rows)
        st.dataframe(df, use_container_width=True)

        st.divider()
        st.subheader("Update Harvest Status")
        col1, col2, col3 = st.columns(3)
        hid    = col1.number_input("Harvest ID", min_value=1, step=1)
        status = col2.selectbox("New Status", ["VERIFIED", "REJECTED"])
        if col3.button("Apply", use_container_width=True):
            try:
                db.verify_harvest(int(hid), status)
                st.success(f"✅ Harvest #{hid} → {status}. Audit log updated automatically.")
                st.rerun()
            except oracledb.DatabaseError as e:
                st.error(f"❌ {ora_error(e)}")

    with tab2:
        st.subheader("Price Deviation Alerts (>20% from WFP benchmark)")
        alerts = db.get_price_alerts()
        if alerts:
            df = pd.DataFrame(alerts)
            st.dataframe(df, use_container_width=True)
            fig = px.bar(df, x="commodity", y="deviation_pct",
                         color="resolution", title="Price Deviation by Commodity (%)")
            st.plotly_chart(fig, use_container_width=True)
        else:
            st.info("No price deviation alerts.")


# ── Admin dashboard ───────────────────────────────────────────────────────────
def page_admin():
    user = st.session_state.user
    st.title(f"🔐 System Admin Dashboard — {user['username']}")

    stats = db.get_system_stats()
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Active Farmers",    stats["active_farmers"])
    c2.metric("Pending Harvests",  stats["pending_harvests"])
    c3.metric("Pending Loans",     stats["pending_loans"])
    c4.metric("Portfolio (RWF)",   f"{stats['portfolio_rwf']:,.0f}")

    tab1, tab2 = st.tabs(["Audit Trail", "District Portfolio"])

    with tab1:
        st.subheader("Transaction Audit Log")
        limit = st.slider("Show last N records", 10, 500, 100)
        rows  = db.get_audit_trail(limit)
        if rows:
            df = pd.DataFrame(rows)
            # Colour-code by action
            def colour_action(val):
                colours = {"INSERT": "background-color:#d4edda",
                           "UPDATE": "background-color:#fff3cd",
                           "DELETE": "background-color:#f8d7da"}
                return colours.get(val, "")
            styled = df.style.applymap(colour_action, subset=["action"])
            st.dataframe(styled, use_container_width=True)
        else:
            st.info("Audit log is empty.")

    with tab2:
        st.subheader("District Loan Portfolio")
        rows = db.get_district_portfolio()
        if rows:
            df = pd.DataFrame(rows)
            col1, col2 = st.columns(2)
            with col1:
                fig = px.bar(df, x="district", y="total_approved",
                             title="Total Approved Loans by District (RWF)",
                             labels={"total_approved": "RWF"})
                st.plotly_chart(fig, use_container_width=True)
            with col2:
                fig2 = px.pie(df, names="district", values="farmers",
                              title="Active Farmers by District")
                st.plotly_chart(fig2, use_container_width=True)
            st.dataframe(df, use_container_width=True)


# ── Router ────────────────────────────────────────────────────────────────────
def main():
    if "user" not in st.session_state:
        page_login()
        return

    user = st.session_state.user
    with st.sidebar:
        st.markdown(f"**{user['username']}**  \n`{user['role']}`")
        if st.button("Logout"):
            logout()
            st.rerun()

    role = user["role"]
    if role == "FARMER":
        page_farmer()
    elif role == "OFFICER":
        page_officer()
    elif role == "ADMIN":
        page_admin()
    else:
        st.error(f"Unknown role: {role}")


if __name__ == "__main__":
    main()

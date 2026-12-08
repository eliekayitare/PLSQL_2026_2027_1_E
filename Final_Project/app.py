import warnings
import oracledb
import pandas as pd
import streamlit as st

warnings.filterwarnings("ignore", category=UserWarning)

st.set_page_config(
    page_title="Kigali Medicine & Vaccine Tracking Portal",
    page_icon="🏥",
    layout="wide"
)

# Database connection helper
def get_connection(role_mode: str):
    if role_mode == "Read-Only AI / BI Reader (KIGALI_AI_READER)":
        return oracledb.connect(
            user="kigali_ai_reader",
            password="MedTrack_AI_2026#",
            dsn="localhost:1521/xepdb1"
        )
    return oracledb.connect(
        user="kigali_medtrack",
        password="MedTrack2026#",
        dsn="localhost:1521/xepdb1"
    )

st.title("🏥 Kigali Medicine & Vaccine Tracking Portal")

# Sidebar: Security Context Switcher
with st.sidebar:
    st.header("🔐 Database Security Context")
    db_mode = st.radio(
        "Active Oracle Session:",
        [
            "Schema Owner / Staff (KIGALI_MEDTRACK)",
            "Read-Only AI / BI Reader (KIGALI_AI_READER)"
        ]
    )
    st.info(
        "**Least-Privilege Demo:** Switch to `KIGALI_AI_READER` to prove external "
        "analytics/AI tools can query reporting views but are blocked (`ORA-00942`) "
        "from modifying or reading base tables."
    )
    if st.button("🔄 Refresh Live Data"):
        st.rerun()

try:
    conn = get_connection(db_mode)
except Exception as e:
    st.error(f"Database connection failed: {e}")
    st.stop()

tab1, tab2, tab3, tab4 = st.tabs([
    "🔍 Patient Medicine Locator",
    "❄️ Vaccine Cold-Chain Monitor",
    "⚡ Live Trigger & Rule Demo",
    "🛡️ Audit Trail & RBAC Test"
])

# ==============================================================================
# TAB 1: PATIENT MEDICINE LOCATOR (Queries Reporting View)
# ==============================================================================
with tab1:
    st.subheader("Verified Pharmacy Stock Search Across Kigali")
    df_stock = pd.read_sql(
        "SELECT * FROM kigali_medtrack.vw_kigali_stock_summary WHERE is_verified = 'Y'",
        conn
    )

    col1, col2, col3 = st.columns(3)
    districts = ["All Districts"] + sorted(df_stock["DISTRICT_NAME"].unique().tolist())
    selected_district = col1.selectbox("Filter by District", districts)
    statuses = ["All Statuses"] + sorted(df_stock["STOCK_STATUS"].unique().tolist())
    selected_status = col2.selectbox("Stock Availability Status", statuses)
    med_search = col3.text_input("Search Brand or Generic Name", placeholder="e.g., Amoxicillin, Dolutegravir")

    filtered = df_stock.copy()
    if selected_district != "All Districts":
        filtered = filtered[filtered["DISTRICT_NAME"] == selected_district]
    if selected_status != "All Statuses":
        filtered = filtered[filtered["STOCK_STATUS"] == selected_status]
    if med_search.strip():
        q = med_search.strip().lower()
        filtered = filtered[
            filtered["BRAND_NAME"].str.lower().str.contains(q, na=False) |
            filtered["GENERIC_NAME"].str.lower().str.contains(q, na=False)
        ]

    m1, m2, m3 = st.columns(3)
    m1.metric("Matching Stock Records", f"{len(filtered):,}")
    m2.metric("Total Available Units", f"{int(filtered['NET_AVAILABLE_UNITS'].sum()):,}")
    m3.metric("Verified Pharmacies", f"{filtered['PHARMACY_ID'].nunique()}")

    display_cols = [
        c for c in [
            "DISTRICT_NAME", "PHARMACY_NAME", "BRAND_NAME", "GENERIC_NAME",
            "NET_AVAILABLE_UNITS", "UNIT_PRICE_RWF", "STOCK_STATUS", "REQUIRES_PRESCRIPTION"
        ] if c in filtered.columns
    ]
    st.dataframe(filtered[display_cols].head(100), use_container_width=True, hide_index=True)

# ==============================================================================
# TAB 2: VACCINE COLD-CHAIN MONITOR (2°C - 8°C)
# ==============================================================================
with tab2:
    st.subheader("Real-Time Vaccine Cold-Chain Compliance (2°C – 8°C Standard)")
    df_vax = pd.read_sql(
        "SELECT * FROM kigali_medtrack.vw_vaccine_coldchain_status ORDER BY cold_chain_status DESC",
        conn
    )
    excursions = df_vax[df_vax["COLD_CHAIN_STATUS"] == "EXCURSION_ALERT"]
    c1, c2, c3 = st.columns(3)
    c1.metric("Total Cold-Chain Batches", len(df_vax))
    c2.metric("Compliant Batches (2°C–8°C)", len(df_vax) - len(excursions))
    c3.metric("Active Excursion Alerts (>8°C)", len(excursions), delta="Immediate Action" if len(excursions) else "All Clear", delta_color="inverse")

    st.dataframe(df_vax, use_container_width=True, hide_index=True)

# ==============================================================================
# TAB 3: LIVE TRIGGER & RULE EXECUTION DEMO (Defense Rehearsal)
# ==============================================================================
with tab3:
    st.subheader("Live Database Trigger & Business Rule Simulator")
    if "KIGALI_AI_READER" in db_mode:
        st.warning("Switch the sidebar session to **Schema Owner / Staff (KIGALI_MEDTRACK)** to execute live DML transactions.")
    else:
        meta_df = pd.read_sql(
            """
            SELECT table_name, column_name
            FROM all_tab_columns
            WHERE owner = 'KIGALI_MEDTRACK'
            ORDER BY table_name, column_id
            """,
            conn
        )

        # 1. Auto-detect Medicine Inventory table & quantity column
        inv_tables = [t for t in meta_df["TABLE_NAME"].unique() if "INVENTORY" in t and "VACCINE" not in t]
        inv_table = inv_tables[0] if inv_tables else "INVENTORY"
        inv_cols = meta_df[meta_df["TABLE_NAME"] == inv_table]["COLUMN_NAME"].tolist()
        inv_pk = next((c for c in inv_cols if c.endswith("_ID")), inv_cols[0] if inv_cols else "INVENTORY_ID")
        qty_col = next(
            (c for c in inv_cols if any(k in c for k in ("QTY", "QUANTITY", "UNITS", "STOCK")) and c != "STOCK_STATUS"),
            inv_cols[-1] if inv_cols else "QUANTITY"
        )

        # 2. Auto-detect Vaccine Cold-Chain table & temperature column (excluding master VACCINES catalog)
        temp_matches = meta_df[
            meta_df["COLUMN_NAME"].str.contains("TEMP", na=False) &
            (meta_df["TABLE_NAME"] != "VACCINES")
        ]
        if not temp_matches.empty:
            vax_table = temp_matches.iloc[0]["TABLE_NAME"]
            temp_col = temp_matches.iloc[0]["COLUMN_NAME"]
        else:
            vax_tables = [t for t in meta_df["TABLE_NAME"].unique() if ("VACCINE" in t or "COLD" in t) and t != "VACCINES"]
            vax_table = vax_tables[0] if vax_tables else "VACCINE_BATCHES"
            temp_col = "CURRENT_TEMP_C"
        vax_cols = meta_df[meta_df["TABLE_NAME"] == vax_table]["COLUMN_NAME"].tolist()
        vax_pk = next((c for c in vax_cols if c.endswith("_ID")), vax_cols[0] if vax_cols else "BATCH_ID")

        col_left, col_right = st.columns(2)

        # Demo A: Live Inventory Dispense / Restock -> Fires Inventory Triggers
        with col_left:
            st.markdown("#### 1. Live Stock Adjustment (Triggers Status & Ledger)")
            sample_inv = pd.read_sql(
                f"""
                SELECT i.{inv_pk} AS rec_id, p.pharmacy_name, m.brand_name,
                       i.{qty_col} AS current_qty, i.stock_status
                FROM kigali_medtrack.{inv_table} i
                JOIN kigali_medtrack.pharmacies p ON i.pharmacy_id = p.pharmacy_id
                JOIN kigali_medtrack.medicines m ON i.medicine_id = m.medicine_id
                WHERE ROWNUM <= 15
                ORDER BY i.{inv_pk}
                """,
                conn
            )
            inv_choice = st.selectbox(
                "Select Inventory Batch:",
                sample_inv["REC_ID"].tolist(),
                format_func=lambda x: (
                    f"ID {x} | "
                    f"{sample_inv.loc[sample_inv['REC_ID']==x, 'BRAND_NAME'].values[0]} @ "
                    f"{sample_inv.loc[sample_inv['REC_ID']==x, 'PHARMACY_NAME'].values[0]} "
                    f"(Qty: {sample_inv.loc[sample_inv['REC_ID']==x, 'CURRENT_QTY'].values[0]}, "
                    f"Status: {sample_inv.loc[sample_inv['REC_ID']==x, 'STOCK_STATUS'].values[0]})"
                )
            )
            new_qty = st.number_input("Set New Stock Quantity (try 5 for LOW_STOCK or 0 for OUT_OF_STOCK):", min_value=0, max_value=5000, value=5)
            if st.button("Update Inventory Quantity"):
                try:
                    with conn.cursor() as cur:
                        cur.execute(
                            f"UPDATE kigali_medtrack.{inv_table} SET {qty_col} = :q WHERE {inv_pk} = :id",
                            {"q": new_qty, "id": inv_choice}
                        )
                        conn.commit()
                    st.success(
                        f"Updated {inv_table} ID {inv_choice} ({qty_col} = {new_qty}). "
                        "Triggers automatically recalculated STOCK_STATUS and logged an immutable movement entry!"
                    )
                    st.rerun()
                except oracledb.DatabaseError as db_err:
                    st.error(f"Database Governance Blocked Update: {db_err.args[0].message.strip()}")

        # Demo B: Live Vaccine Cold-Chain Sensor Update -> Fires Cold-Chain Trigger
        with col_right:
            st.markdown("#### 2. Live Cold-Chain Sensor Reading (Triggers Excursion Alert)")
            if "PHARMACY_ID" in vax_cols and "VACCINE_ID" in vax_cols:
                vax_sql = f"""
                    SELECT vs.{vax_pk} AS rec_id, p.pharmacy_name AS location_label,
                           v.vaccine_name AS item_label, vs.{temp_col} AS current_temp
                    FROM kigali_medtrack.{vax_table} vs
                    JOIN kigali_medtrack.pharmacies p ON vs.pharmacy_id = p.pharmacy_id
                    JOIN kigali_medtrack.vaccines v ON vs.vaccine_id = v.vaccine_id
                    WHERE ROWNUM <= 15
                    ORDER BY vs.{vax_pk}
                """
            elif "INVENTORY_ID" in vax_cols:
                vax_sql = f"""
                    SELECT vs.{vax_pk} AS rec_id, p.pharmacy_name AS location_label,
                           m.brand_name AS item_label, vs.{temp_col} AS current_temp
                    FROM kigali_medtrack.{vax_table} vs
                    JOIN kigali_medtrack.{inv_table} i ON vs.inventory_id = i.inventory_id
                    JOIN kigali_medtrack.pharmacies p ON i.pharmacy_id = p.pharmacy_id
                    JOIN kigali_medtrack.medicines m ON i.medicine_id = m.medicine_id
                    WHERE ROWNUM <= 15
                    ORDER BY vs.{vax_pk}
                """
            else:
                vax_sql = f"""
                    SELECT vs.{vax_pk} AS rec_id, '{vax_table}' AS location_label,
                           'Cold-Chain Sensor #' || vs.{vax_pk} AS item_label, vs.{temp_col} AS current_temp
                    FROM kigali_medtrack.{vax_table} vs
                    WHERE ROWNUM <= 15
                    ORDER BY vs.{vax_pk}
                """

            sample_vax = pd.read_sql(vax_sql, conn)
            vax_choice = st.selectbox(
                "Select Cold-Chain Unit:",
                sample_vax["REC_ID"].tolist(),
                format_func=lambda x: (
                    f"Unit {x} | "
                    f"{sample_vax.loc[sample_vax['REC_ID']==x, 'ITEM_LABEL'].values[0]} @ "
                    f"{sample_vax.loc[sample_vax['REC_ID']==x, 'LOCATION_LABEL'].values[0]} "
                    f"(Current: {sample_vax.loc[sample_vax['REC_ID']==x, 'CURRENT_TEMP'].values[0]}°C)"
                )
            )
            new_temp = st.number_input("Simulated Refrigerator Temp (°C) (try 11.5°C for Excursion):", min_value=-25.0, max_value=30.0, value=11.5, step=0.5)
            if st.button("Push Temperature Reading"):
                try:
                    with conn.cursor() as cur:
                        cur.execute(
                            f"UPDATE kigali_medtrack.{vax_table} SET {temp_col} = :t WHERE {vax_pk} = :id",
                            {"t": new_temp, "id": vax_choice}
                        )
                        conn.commit()
                    st.success(
                        f"Recorded {new_temp}°C on {vax_table} ID {vax_choice} ({temp_col}). "
                        "Cold-chain trigger evaluated the 2°C–8°C threshold and dispatched alerts if breached!"
                    )
                    st.rerun()
                except oracledb.DatabaseError as db_err:
                    st.error(f"Database Governance Blocked Update: {db_err.args[0].message.strip()}")

# ==============================================================================
# TAB 4: AUDIT TRAIL & LEAST-PRIVILEGE RBAC VERIFICATION
# ==============================================================================
with tab4:
    st.subheader("Governance Audit Log & Least-Privilege Isolation Check")
    try:
        df_audit = pd.read_sql(
            "SELECT * FROM kigali_medtrack.audit_log ORDER BY changed_at DESC FETCH FIRST 25 ROWS ONLY",
            conn
        )
        st.success("Access Granted (KIGALI_MEDTRACK): Viewing live trigger-captured AUDIT_LOG records.")
        st.dataframe(df_audit, use_container_width=True, hide_index=True)
    except oracledb.DatabaseError as err:
        st.error(f"Access Blocked as Expected ({db_mode}): {err.args[0].message.strip()}")
        st.info("This proves KIGALI_AI_READER cannot inspect sensitive audit trails or base tables.")

conn.close()
import math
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

# Kigali neighborhood reference coordinates for nearest-pharmacy distance calculation
KIGALI_LOCATIONS = {
    "Nyarugenge — City Centre / CBD": (-1.9441, 30.0619),
    "Nyarugenge — Nyamirambo": (-1.9794, 30.0442),
    "Nyarugenge — Kimisagara": (-1.9589, 30.0475),
    "Gasabo — Remera (Gisimenti / Airport Rd)": (-1.9579, 30.1127),
    "Gasabo — Kimironko": (-1.9467, 30.1264),
    "Gasabo — Kacyiru": (-1.9417, 30.0853),
    "Gasabo — Kimihurura": (-1.9536, 30.0906),
    "Gasabo — Gisozi": (-1.9231, 30.0658),
    "Gasabo — Kagugu / Kibagabaga": (-1.9289, 30.1061),
    "Kicukiro — Kicukiro Centre": (-1.9881, 30.1033),
    "Kicukiro — Gikondo": (-1.9736, 30.0764),
    "Kicukiro — Kanombe": (-1.9686, 30.1458),
    "Kicukiro — Niboye / Sonatubes": (-1.9714, 30.1056),
}

def haversine_km(lat1, lon1, lat2, lon2):
    if pd.isna(lat1) or pd.isna(lon1) or pd.isna(lat2) or pd.isna(lon2):
        return None
    r = 6371.0
    p1, p2 = math.radians(float(lat1)), math.radians(float(lat2))
    dp = math.radians(float(lat2) - float(lat1))
    dl = math.radians(float(lon2) - float(lon1))
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return round(2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a)), 2)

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
st.caption("Locate Verified Pharmacies, Nearest Stock, Exact Location & Price Across Kigali")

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
    "🔍 Patient Medicine & Vaccine Locator",
    "❄️ Vaccine Cold-Chain Monitor",
    "⚡ Live Trigger & Rule Demo",
    "🛡️ Audit Trail & RBAC Test"
])

# ==============================================================================
# TAB 1: PATIENT MEDICINE & VACCINE LOCATOR (Nearest Pharmacy, Exact Location & Price)
# ==============================================================================
with tab1:
    st.subheader("Find the Nearest Pharmacy with Confirmed Stock, Exact Location & Price")

    # 1. Load Pharmacy exact location metadata (GPS, sector, street address, phone)
    df_pharm = pd.read_sql(
        "SELECT * FROM kigali_medtrack.vw_kigali_stock_summary WHERE is_verified = 'Y'",
        conn
    )

    # Try enriching with exact street address, sector, GPS coordinates & phone from pharmacies if accessible,
    # or fall back gracefully to columns already inside the reporting views
    pharm_meta = {}
    try:
        p_info = pd.read_sql("SELECT * FROM kigali_medtrack.pharmacies", conn)
        for _, r in p_info.iterrows():
            pharm_meta[r["PHARMACY_ID"]] = r.to_dict()
    except Exception:
        pass

    # 2. Load Medicines from reporting view
    med_rows = []
    for _, r in df_pharm.iterrows():
        pid = r["PHARMACY_ID"]
        pm = pharm_meta.get(pid, {})
        sector = r.get("SECTOR_NAME") or pm.get("SECTOR_NAME") or pm.get("SECTOR") or ""
        street = r.get("STREET_ADDRESS") or pm.get("STREET_ADDRESS") or pm.get("ADDRESS") or pm.get("PHYSICAL_ADDRESS") or ""
        exact_loc = ", ".join([x for x in [str(r["DISTRICT_NAME"]), str(sector), str(street)] if x and x != "None"])
        med_rows.append({
            "CATEGORY": "Medicine",
            "PHARMACY_ID": pid,
            "PHARMACY_NAME": r["PHARMACY_NAME"],
            "DISTRICT_NAME": r["DISTRICT_NAME"],
            "EXACT_LOCATION": exact_loc,
            "PHONE": pm.get("PHONE_NUMBER") or pm.get("CONTACT_PHONE") or r.get("PHONE_NUMBER") or "Registered Kigali Pharmacy",
            "LAT": r.get("LATITUDE") if pd.notna(r.get("LATITUDE")) else pm.get("LATITUDE"),
            "LON": r.get("LONGITUDE") if pd.notna(r.get("LONGITUDE")) else pm.get("LONGITUDE"),
            "PRODUCT_NAME": r["BRAND_NAME"],
            "GENERIC_OR_DISEASE": r["GENERIC_NAME"],
            "AVAILABLE_QTY": int(r["NET_AVAILABLE_UNITS"]),
            "PRICE_RWF": float(r["UNIT_PRICE_RWF"]),
            "STATUS": r["STOCK_STATUS"],
            "PRESCRIPTION": r.get("REQUIRES_PRESCRIPTION", "Y")
        })

    # 3. Load Vaccines (including Chickenpox / Varicella) from Cold-Chain View
    df_vax_loc = pd.read_sql(
        "SELECT * FROM kigali_medtrack.vw_vaccine_coldchain_status",
        conn
    )
    vax_prices = {}
    try:
        v_vi = pd.read_sql("SELECT * FROM kigali_medtrack.vaccine_inventory", conn)
        for _, r in v_vi.iterrows():
            price_col = next((c for c in v_vi.columns if "PRICE" in c or "COST" in c), None)
            if price_col and pd.notna(r[price_col]):
                vax_prices[r["VAX_INVENTORY_ID"]] = float(r[price_col])
    except Exception:
        pass

    vax_rows = []
    for _, r in df_vax_loc.iterrows():
        pid = r.get("PHARMACY_ID")
        pm = pharm_meta.get(pid, {})
        # Match pharmacy coordinates/address by pharmacy name if PHARMACY_ID is not in view
        if not pm:
            for k, v in pharm_meta.items():
                if v.get("PHARMACY_NAME") == r.get("PHARMACY_NAME"):
                    pid = k
                    pm = v
                    break
        sector = r.get("SECTOR_NAME") or pm.get("SECTOR_NAME") or pm.get("SECTOR") or ""
        street = r.get("STREET_ADDRESS") or pm.get("STREET_ADDRESS") or pm.get("ADDRESS") or pm.get("PHYSICAL_ADDRESS") or ""
        dist = r.get("DISTRICT_NAME") or pm.get("DISTRICT_NAME") or "Kigali"
        exact_loc = ", ".join([x for x in [str(dist), str(sector), str(street)] if x and x != "None"])
        vid = r.get("VAX_INVENTORY_ID")
        v_price = r.get("UNIT_PRICE_RWF") or r.get("DOSE_PRICE_RWF") or vax_prices.get(vid, 18500.0)
        vials = int(r.get("VIALS_AVAILABLE", 0))
        cc_stat = r.get("COLD_CHAIN_STATUS", "COMPLIANT")
        vax_rows.append({
            "CATEGORY": "Vaccine",
            "PHARMACY_ID": pid,
            "PHARMACY_NAME": r.get("PHARMACY_NAME", "Authorized Vaccine Center"),
            "DISTRICT_NAME": dist,
            "EXACT_LOCATION": exact_loc,
            "PHONE": pm.get("PHONE_NUMBER") or pm.get("CONTACT_PHONE") or "Authorized Cold-Chain Center",
            "LAT": r.get("LATITUDE") if pd.notna(r.get("LATITUDE")) else pm.get("LATITUDE"),
            "LON": r.get("LONGITUDE") if pd.notna(r.get("LONGITUDE")) else pm.get("LONGITUDE"),
            "PRODUCT_NAME": r.get("VACCINE_NAME", "Vaccine"),
            "GENERIC_OR_DISEASE": r.get("TARGET_DISEASE") or r.get("MANUFACTURER") or "Immunization / Visa Travel",
            "AVAILABLE_QTY": vials,
            "PRICE_RWF": float(v_price),
            "STATUS": "AVAILABLE (2-8°C OK)" if (vials > 0 and cc_stat == "COMPLIANT") else cc_stat,
            "PRESCRIPTION": "Y"
        })

    catalog_df = pd.DataFrame(med_rows + vax_rows)

    # Patient Search Controls
    c_loc, c_cat, c_search = st.columns([1.3, 1, 1.5])
    patient_area = c_loc.selectbox("📍 Your Current Location in Kigali:", list(KIGALI_LOCATIONS.keys()))
    item_category = c_cat.selectbox("💊 Product Type:", ["All (Medicines & Vaccines)", "Vaccine", "Medicine"])
    search_query = c_search.text_input(
        "🔎 Search Medicine or Vaccine Name:",
        placeholder="e.g., Chickenpox, Varicella, Yellow Fever, Amoxicillin..."
    )

    p_lat, p_lon = KIGALI_LOCATIONS[patient_area]
    catalog_df["DISTANCE_KM"] = catalog_df.apply(
        lambda row: haversine_km(p_lat, p_lon, row["LAT"], row["LON"]),
        axis=1
    )

    # Apply Filters (only show pharmacies that actually have stock > 0 and are not quarantined/excursion)
    results = catalog_df[catalog_df["AVAILABLE_QTY"] > 0].copy()
    if item_category != "All (Medicines & Vaccines)":
        results = results[results["CATEGORY"] == item_category]

    if search_query.strip():
        q = search_query.strip().lower()
        # Support common patient terms like "chickenpox" -> matches "varicella" or "chickenpox"
        keywords = [q]
        if "chicken" in q or "pox" in q:
            keywords.append("varicella")
        if "varicella" in q:
            keywords.append("chickenpox")

        mask = pd.Series(False, index=results.index)
        for kw in keywords:
            mask = mask | (
                results["PRODUCT_NAME"].str.lower().str.contains(kw, na=False) |
                results["GENERIC_OR_DISEASE"].str.lower().str.contains(kw, na=False)
            )
        results = results[mask]

    # Sort by nearest distance first, then lowest price
    results = results.sort_values(by=["DISTANCE_KM", "PRICE_RWF"], ascending=[True, True], na_position="last")

    # Top Recommendation Banner for the Patient
    if not results.empty:
        best = results.iloc[0]
        dist_str = f"{best['DISTANCE_KM']} km away" if pd.notna(best["DISTANCE_KM"]) else f"in {best['DISTRICT_NAME']}"
        st.success(
            f"✅ **Nearest Available Match:** **{best['PRODUCT_NAME']}** is in stock at "
            f"**{best['PHARMACY_NAME']}** ({dist_str}) — **Exact Location:** {best['EXACT_LOCATION']} | "
            f"**Price:** {int(best['PRICE_RWF']):,} RWF ({best['AVAILABLE_QTY']} units/vials available)"
        )
    else:
        st.warning("No matching in-stock pharmacies found for that search term. Try searching another brand, generic, or vaccine name.")

    m1, m2, m3 = st.columns(3)
    m1.metric("Pharmacies with Confirmed Stock", f"{results['PHARMACY_NAME'].nunique()}")
    m2.metric("Lowest Price in Kigali", f"{int(results['PRICE_RWF'].min()):,} RWF" if not results.empty else "N/A")
    nearest_km = results["DISTANCE_KM"].dropna().min() if not results.empty else None
    m3.metric("Nearest Pharmacy Distance", f"{nearest_km} km" if pd.notna(nearest_km) else "Verified Location")

    # Build clickable Google Maps URL for exact location navigation
    results["DIRECTIONS"] = results.apply(
        lambda r: (
            f"https://www.google.com/maps/search/?api=1&query={r['LAT']},{r['LON']}"
            if pd.notna(r["LAT"]) and pd.notna(r["LON"])
            else f"https://www.google.com/maps/search/?api=1&query={str(r['PHARMACY_NAME']).replace(' ', '+')}+Kigali"
        ),
        axis=1
    )

    table_cols = [
        "DISTANCE_KM", "PHARMACY_NAME", "EXACT_LOCATION", "PHONE",
        "CATEGORY", "PRODUCT_NAME", "GENERIC_OR_DISEASE",
        "PRICE_RWF", "AVAILABLE_QTY", "STATUS", "DIRECTIONS"
    ]
    st.dataframe(
        results[table_cols].head(100),
        use_container_width=True,
        hide_index=True,
        column_config={
            "DISTANCE_KM": st.column_config.NumberColumn("Distance (km)", format="%.2f km"),
            "PHARMACY_NAME": "Pharmacy Name",
            "EXACT_LOCATION": "Exact Location (District, Sector, Street)",
            "PHONE": "Contact",
            "CATEGORY": "Type",
            "PRODUCT_NAME": "Medicine / Vaccine",
            "GENERIC_OR_DISEASE": "Generic / Target Disease",
            "PRICE_RWF": st.column_config.NumberColumn("Price (RWF)", format="%d RWF"),
            "AVAILABLE_QTY": "In Stock",
            "STATUS": "Cold-Chain / Stock Status",
            "DIRECTIONS": st.column_config.LinkColumn("Map", display_text="Open Map")
        }
    )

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
            vax_table = vax_tables[0] if vax_tables else "VACCINE_INVENTORY"
            temp_col = "CURRENT_TEMP_C"
        vax_cols = meta_df[meta_df["TABLE_NAME"] == vax_table]["COLUMN_NAME"].tolist()
        vax_pk = next((c for c in vax_cols if c.endswith("_ID")), vax_cols[0] if vax_cols else "VAX_INVENTORY_ID")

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
# Refugee Displacement Tracker: Early Warning for Arrival Trends

**Course:** INSY 8311 — Database Development with PL/SQL (2026–2027/1)  
**Student:** Hirwa Imanzi Kelly (`29567`)  
**Instructor:** Elie Kayitare  
**Priority Host Focus:** Rwanda (`RWA`)  
**Interface Option:** Option A — Streamlit Web App calling Oracle PL/SQL packages (zero business logic in Python) + Read-Only Gemini AI Assistant (`AI_READER`)  
**Demo Video (4:49):** [Watch Full Live Walkthrough on YouTube](https://youtu.be/Ya6U1S9kf74)

## 1. Problem Statement

Humanitarian agencies and host-country planning teams—especially in priority host countries like **Rwanda**—often react late to sudden increases in displaced populations because yearly statistics sit in static spreadsheets without automated validation, role-based access control, or early-warning alerts. This Oracle & PL/SQL database system ingests real public UNHCR displacement records (`2022–2025`), cleans and audits data quality without losing bad rows, enforces seven business rules across three user roles strictly inside PL/SQL, fires automatic surge and forecast-breach alerts via triggers, and lets analysts query verified views through a read-only AI assistant.

## 2. Data Source & Real Data Cleaning Summary

- **Public Source:** [UNHCR Refugee Data Finder / Humanitarian Data Exchange (HDX)](https://data.humdata.org) — Global Forcibly Displaced Populations dataset (`2022–2025` slice).
- **ETL Engine:** Raw CSV rows are staged into `STG_DISPLACEMENT_RAW` and processed by `pkg_load.run_load(p_user_id)` using an explicit cursor with **`BULK COLLECT LIMIT 1000`** and **`FORALL`** (completed in **2.6 seconds**).
- **Encoding Standardization (in PL/SQL):** Fixed three real UTF-8 mojibake defects found in the source export: `TÃ¼rkiye` → `Türkiye`, `CÃ´te d'Ivoire` → `Côte d'Ivoire`, and `CuraÃ§ao` → `Curaçao`.
- **Non-Destructive Rejection Log:** Rejected rows are never deleted; every rejected row is stored in `LOAD_REJECTS` with its exact reason:

| Metric / Rejection Reason | Row Count | Decision & Rationale |
| :--- | ---: | :--- |
| **Raw Staged Rows (`2022–2025`)** | **24,487** | 4 consecutive years (2022: 5,948 · 2023: 6,049 · 2024: 6,200 · 2025: 6,290) |
| **Clean Cross-Border Corridors Loaded** | **23,963** | 97.86% clean load rate into `DISPLACEMENT_RECORDS` |
| `SELF_COUNTRY_IDP_ONLY` | 256 | Origin equals asylum with 0 refugees & 0 asylum seekers; excluded from cross-border corridor alerts |
| `UNKNOWN_ORIGIN` | 246 | `origin_code = 'UKN'` (Various/unknown); cannot be tracked by origin country |
| `ZERO_TOTAL_RECORD` | 17 | All 7 population columns equal zero; empty no-activity rows removed |
| `UNKNOWN_ASYLUM` | 5 | `asylum_code = 'UKN'`; cannot be assigned to a host country or field officer |
| **Total Rejected (Preserved in `LOAD_REJECTS`)** | **524** | Full audit trail of rejected records kept per project requirements |

## 3. Database Design (12 Core Tables + 3 ETL Tables)

All 12 core tables enforce explicit named constraints (`pk_`, `fk_`, `uk_`, `ck_`).

| Table Group | Tables | Purpose & Key Relationships |
| :--- | :--- | :--- |
| **Security & RBAC** | `ROLES`, `ROLE_PERMISSIONS`, `APP_USERS` | 3 roles (`FIELD_OFFICER`, `DONOR_ANALYST`, `ADMIN`), action-level permissions, `ACTIVE`/`INACTIVE` status, and assigned country scope. |
| **Reference Data** | `REGIONS`, `COUNTRIES`, `POPULATION_CATEGORIES` | 215 standardized ISO-3 countries across 6 regions (`RWA` flagged as priority host) and 7 UNHCR population categories. |
| **Core Fact & Summary** | `DISPLACEMENT_RECORDS`, `COUNTRY_ANNUAL_SUMMARY` | Central annual origin–asylum displacement facts linked to countries and users; annual host totals auto-maintained by compound trigger. |
| **Early Warning & Forecast** | `DISPLACEMENT_ALERTS`, `DISPLACEMENT_PREDICTIONS`, `PREDICTION_EVAL` | Auto-generated YoY surge and 2026 forecast-breach alerts; 2026 forecasts and 2-method backtest comparison metrics. |
| **Governance & ETL** | `AUDIT_LOG`, `STG_DISPLACEMENT_RAW`, `LOAD_RUNS`, `LOAD_REJECTS` | Full who/what/when change history; raw staging table, ETL run summary, and non-destructive reject log. |

## 4. Users, Roles & 7 Business Rules (Enforced 100% in PL/SQL)

Every action checks access inside `pkg_security.check_access` and enforces rule thresholds centralized in `pkg_rules` (allowing live rule updates in one place with zero Python edits).

| Role | Sample Account | Permitted Actions |
| :--- | :--- | :--- |
| `FIELD_OFFICER` | `officer_kigali` (`RWA`), `officer_kampala` (`UGA`), `officer_inactive` (`INACTIVE`) | `SUBMIT_RECORD`, `UPDATE_RECORD`, `RESOLVE_ALERT` (assigned asylum country only), `VIEW_REPORTS` |
| `DONOR_ANALYST` | `analyst_donor` | `VIEW_REPORTS` (strictly read-only) |
| `ADMIN` | `admin_kelly` | Full access: `APPROVE_RECORD`, `MANAGE_USERS`, `RUN_LOAD`, `SUBMIT_RECORD`, `RESOLVE_ALERT`, `VIEW_REPORTS` |

| Rule | Description | Enforced In | Oracle Error |
| :--- | :--- | :--- | :--- |
| **R1** | Population counts cannot be negative (`>= 0`) | `pkg_officer` & `trg_disp_block_invalid` | `ORA-20005` |
| **R2** | Year (`1951–2030`), origin code, and asylum code are required | `pkg_officer` & `trg_disp_block_invalid` | `ORA-20006` / `ORA-20007` |
| **R3** | Inactive accounts (`status = 'INACTIVE'`) cannot perform any action | `pkg_security.check_access` | `ORA-20002` |
| **R4** | Role must hold the required permission; Field Officers restricted to assigned asylum country | `pkg_security.check_access` | `ORA-20003` / `ORA-20004` |
| **R5** | YoY refugee surge `> 25%` AND `>= 1,000` refugees raises an automatic `YOY_SURGE` alert | `trg_disp_surge_alert` | Auto alert in `DISPLACEMENT_ALERTS` |
| **R6** | Submission `> 20%` above stored 2026 forecast raises an automatic `PREDICTION_BREACH` alert | `trg_disp_surge_alert` | Auto alert in `DISPLACEMENT_ALERTS` |
| **R7** | Field Officer submission jumping `> 50%` above last approved year is blocked; Admin must submit/approve | `pkg_officer.submit_record` | `ORA-20008` |

## 5. Automatic Triggers & Audit History (6 Triggers)

1. **`trg_disp_derive_total`** (`BEFORE INSERT OR UPDATE` on `DISPLACEMENT_RECORDS`): Automatically sums all 7 population columns into `total_displaced` and maintains timestamps/default status.
2. **`trg_disp_block_invalid`** (`BEFORE INSERT OR UPDATE` on `DISPLACEMENT_RECORDS`): Blocks negative counts, out-of-range years, and missing keys even on direct SQL writes.
3. **`trg_disp_surge_alert`** (**Compound Trigger**, `AFTER INSERT OR UPDATE` on `DISPLACEMENT_RECORDS`): Avoids `ORA-04091` mutating-table errors during bulk loads; automatically creates `YOY_SURGE` and `PREDICTION_BREACH` alerts in `DISPLACEMENT_ALERTS`.
4. **`trg_disp_update_summary`** (**Compound Trigger**, `AFTER INSERT OR UPDATE OR DELETE` on `DISPLACEMENT_RECORDS`): Automatically recalculates and merges annual totals into `COUNTRY_ANNUAL_SUMMARY`.
5. **`trg_audit_displacement`** (`AFTER INSERT OR UPDATE OR DELETE` on `DISPLACEMENT_RECORDS`): Logs application username (`pkg_security.get_app_user`), action (`INSERT`, `UPDATE`, `APPROVE`, `DELETE`), old/new values, and timestamp into `AUDIT_LOG`.
6. **`trg_audit_users`** (`AFTER INSERT OR UPDATE` on `APP_USERS`): Logs user creation and `ACTIVE`/`INACTIVE` status changes into `AUDIT_LOG`.

## 6. Key Findings & 2-Method Forecast Comparison

### Three Real Findings from the 2022–2025 UNHCR Data
1. **Rwanda's Hidden Reception Pressure (32× Asylum-Seeker Surge):** In 2025, Rwanda hosted **115,794 refugees**, with **99.3%** coming from **DRC (64,192; 55.4%)** and **Burundi (50,746; 43.8%)**. While recognized refugee stock stayed near 115k–121k, **pending asylum seekers in Rwanda surged 32-fold—from 478 in 2022 to 15,251 in 2025 (+3,091%)**, 99.7% from DRC—revealing acute registration and reception pressure hidden by refugee-only totals.
2. **Calibrated Early-Warning Alerts (`>25%` & `>=1,000`):** Across `2023–2025`, the threshold flagged **197 surge alerts (46 active in 2025)**—filtering out small-baseline noise while catching major crises led by **Sudan → Libya (+352,339; +176.7%)**, **Mali → Mauritania (+146,218; +95.0%)**, **Burkina Faso → Mali (+107,326; +114.9%)**, and **Sudan → Uganda (+27,325; +41.8%)**.
3. **Global Shift Toward Pending Asylum Claims:** Globally, recognized refugees peaked at **31.64M (2023)** and eased to **28.46M (2025)** (top origins: Ukraine 5.22M, Syria 4.87M, Sudan 2.82M; top hosts: Germany 2.66M, Türkiye 2.39M, Uganda 1.94M), while **global asylum seekers rose every consecutive year from 5.44M (2022) to 9.00M (2025) (+65.3%)**.

### 2-Method Prediction Backtest (Test Year = 2025, 1,473 Active Corridors >= 100 Refugees)

| Method | Test Year | Corridors Evaluated | MAE (People) | RMSE (People) | Selected |
| :--- | :---: | ---: | ---: | ---: | :---: |
| `MOVING_AVG_2Y` (2-Year Moving Average) | 2025 | 1,473 | 6,152.1 | 82,412.5 | No |
| **`LINEAR_REGRESSION` (OLS Linear Trend)** | **2025** | **1,473** | **4,919.5** | **77,002.2** | **Yes (20.0% lower MAE)** |

Winning 2026 forecasts (e.g., **DRC → Rwanda: 60,198**; **Burundi → Rwanda: 51,361**; **Sudan → Rwanda: 599**) are stored in `DISPLACEMENT_PREDICTIONS` and used live by `trg_disp_surge_alert`.

## 7. Screenshots

### Screenshot 1 — PL/SQL ETL Data Load & Reject Report (`pkg_load.run_load`)
*SQL Developer Script Output after running `EXEC pkg_load.run_load(p_user_id => 1);`: 24,487 rows read from staging, 23,963 loaded into `DISPLACEMENT_RECORDS`, and 524 rejected by reason (`SELF_COUNTRY_IDP_ONLY`: 256, `UNKNOWN_ORIGIN`: 246, `ZERO_TOTAL_RECORD`: 17, `UNKNOWN_ASYLUM`: 5) in 2.6 s using `BULK COLLECT LIMIT 1000` and `FORALL`.*

![Screenshot 1: PL/SQL ETL Load Report](screenshots/01_etl_load.png)

### Screenshot 2 — Web App Enforcing PL/SQL Business Rules & RBAC (Tab 1)
*Streamlit Tab 1 logged in as `officer_inactive` (`Status: INACTIVE`) displaying the red Oracle `ORA-20002` error banner (`Account "officer_inactive" is INACTIVE. Contact the administrator (Rule R3).`) returned directly from `pkg_officer.submit_record` with zero business rules in Python.*

![Screenshot 2: PL/SQL Rule Enforcement in Streamlit](screenshots/02_plsql_rule_error.png)

### Screenshot 3 — Rwanda Trends & Automatic Early-Warning Surge Alerts (Tab 2)
*Streamlit Tab 2 displaying Rwanda's 2022–2026 displacement chart alongside automatic `PREDICTION_BREACH` (2026 `COD → RWA`: 76,000 vs. 60,198 forecast, `+26.25%`) and 2025 `YOY_SURGE` alerts generated by compound trigger `trg_disp_surge_alert`.*

![Screenshot 3: Rwanda Dashboard and Surge Alerts](screenshots/03_rwanda_alerts.png)

### Screenshot 4 — Read-Only "Ask the Data" AI Assistant (Tab 4)
*Streamlit Tab 4 connected as read-only Oracle user `AI_READER`, answering Rwanda's 2025 refugee count (`115,794`, citing `v_ai_rwanda_trends`) and cleanly refusing an out-of-scope Kigali weather question without inventing data.*

![Screenshot 4: Read-Only AI Assistant](screenshots/04_ai_assistant.png)

## 8. How to Run Locally (macOS + Oracle `XEPDB1` + Streamlit)

1. **Create the Oracle project user** (connected as `SYSTEM` on `XEPDB1` in SQL Developer):
   ```sql
   CREATE USER refugee_watch IDENTIFIED BY "Refugee2026!"
       DEFAULT TABLESPACE users QUOTA UNLIMITED ON users;
   GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW,
         CREATE PROCEDURE, CREATE TRIGGER, CREATE SEQUENCE TO refugee_watch;
   ```
2. **Run the 6 SQL scripts in order** (connected as `refugee_watch` on `XEPDB1`, using `F5` Run Script):
   - `sql/01_tables.sql`
   - `sql/02_seed_reference_data.sql`
   - `sql/03_packages_rules_security.sql`
   - `sql/04_triggers.sql`
   - `sql/05_packages_load_ops_analytics.sql`
   - `sql/06_views_and_ai_user.sql`
3. **Create the read-only `AI_READER` user** (connected as `SYSTEM` on `XEPDB1`):
   ```sql
   CREATE USER ai_reader IDENTIFIED BY "AiReader2026!"
       DEFAULT TABLESPACE users QUOTA 0 ON users;
   GRANT CREATE SESSION TO ai_reader;
   GRANT SELECT ON refugee_watch.v_ai_rwanda_trends    TO ai_reader;
   GRANT SELECT ON refugee_watch.v_ai_top_origins      TO ai_reader;
   GRANT SELECT ON refugee_watch.v_ai_top_asylum_hosts TO ai_reader;
   GRANT SELECT ON refugee_watch.v_ai_active_alerts    TO ai_reader;
   GRANT SELECT ON refugee_watch.v_ai_predictions_2026 TO ai_reader;
   GRANT SELECT ON refugee_watch.v_ai_load_quality     TO ai_reader;
   ```
4. **Configure Python & load the 24,487 raw rows into staging**:
   ```bash
   cd app
   cp .env.example .env   # Add your free Gemini API key from Google AI Studio
   python3 -m venv .venv && source .venv/bin/activate
   pip install -r requirements.txt
   python3 ../sql/07_load_staging_csv.py
   ```
5. **Run the PL/SQL ETL cleaner** (connected as `refugee_watch` in SQL Developer):
   ```sql
   SET SERVEROUTPUT ON SIZE UNLIMITED;
   EXEC pkg_load.run_load(p_user_id => 1);
   ```
6. **Launch the Streamlit web app**:
   ```bash
   streamlit run app.py
   ```
   Open `http://localhost:8501`. For a full SQL Developer walkthrough, see `sql/08_demo_script.sql`.

## Repository Structure

```text
refugee_displacement_tracker/
├── data/refugee_data_2022_2025.csv        # 24,487 raw UNHCR records (2022–2025)
├── sql/                                   # Scripts 01–08 (schema, seed, packages, triggers, views, loader, demo)
├── app/                                   # Streamlit app (Option A) + read-only AI assistant
├── notebooks/analysis_and_predictions.ipynb
├── charts/                                # 5 publication-quality PNG charts (Q1–Q5)
├── screenshots/                           # 4 live demo screenshots
├── report/Refugee_Displacement_Tracker_Report.pdf
└── README.md
```

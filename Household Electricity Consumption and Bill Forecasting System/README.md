# Household Electricity Consumption and Bill Forecasting System

**Course:** INSY 8311 – Database Development with PL/SQL (2026–2027/1)  
**Student:** MUHIRE Daddy (ID: `29637`)  
**Instructor:** Elie KAYITARE  
**Git Branch:** `29637_Daddy_Muhire_finalproject`

---

## 1. Problem Overview & Roles
Residential households and small commercial customers lack real-time visibility into hourly appliance usage, evening peak spikes, and progressive electricity tariff brackets (Tier 1: `0–15 kWh`, Tier 2: `15–50 kWh`, Tier 3: `>50 kWh`), leading to sudden bill shocks and prepaid token depletion.

This Oracle PL/SQL system supports three role-governed user profiles:
- **Household Consumer (`CONSUMER`)**: Registers appliances, configures monthly kWh/RWF budget thresholds, submits validated smart-meter readings, generates progressive bills & EOM forecasts, and queries insights via natural-language Q&A.
- **Utility Billing Officer (`BILLING_OFFICER`)**: Updates progressive tariff brackets, verifies flagged anomaly readings, reviews rejected staging records, and triggers grid-wide monthly billing.
- **System Administrator (`ADMIN`)**: Activates/suspends/deactivates user accounts, reassigns roles, executes ETL cleaning batches, and audits `AUDIT_HISTORY` trigger logs.

---

## 2. Repository Structure
```
├── 29637_MUHIRE_Daddy_Proposal.pdf
├── data/
│   ├── power_marketing_customer_electricity_dataset.csv   # 15,000 real Kaggle hourly records
│   └── dirty_meter_qa_feed.csv                            # 16-row QA batch testing cleaning & rejections
├── sql/
│   ├── 01_schema_ddl.sql              # 13 normalized tables, PK/FK/CHECK/UNIQUE constraints, indexes
│   ├── 02_seed_reference_data.sql     # 3-role users + progressive 3-tier tariff schedules
│   ├── 03_security_and_triggers.sql   # PKG_SECURITY_CTX (ORA-20001..20007) + 5 triggers
│   ├── 04_etl_cleaning_pkg.sql        # PKG_ENERGY_ETL (BULK COLLECT / FORALL, unit std, rejection audit)
│   ├── 05_business_pkg.sql            # PKG_ENERGY_APP (business rules, billing, forecasts, DBMS_OUTPUT)
│   ├── 06_analytics_views.sql         # Analytical & restricted VW_* views for Q1-Q5 & Ask Your System
│   ├── 07_verification_tests.sql      # PL/SQL test suite verifying all 7 business rules & triggers
│   ├── 08_extra_triggers.sql          # TRG_BILL_TOTAL_AND_LOCK (ORA-20008) + TRG_ALERT_FLAG_BUDGET
│   └── 09_assistant_readonly_user.sql # optional: SELECT-only Oracle user for the AI assistant
├── scripts/
│   ├── db_config.py                   # Oracle thin-mode connection & SQL script runner
│   ├── setup_oracle_and_load.py       # Deploys schema/PLSQL, stages CSVs, runs ETL & tests
│   ├── analytics_and_forecast.py      # Answers Q1-Q5, builds charts, extracts 3 findings & forecasts
│   ├── ask_your_system.py             # Ollama natural-language Q&A restricted to VW_* views
│   ├── generate_report_pdf.py         # Builds reports/29637_MUHIRE_Daddy_Final_Report.pdf
│   ├── db_adapter.py                  # PL/SQL gateway; embedded SQLite twin (triggers + rules) when Oracle is offline
│   └── test_system.py                 # 18 automated checks (rules, triggers, SQL safety, chatbot incl. fake-Ollama)
├── .streamlit/config.toml             # theme
├── app/
│   └── streamlit_app.py               # Option A Streamlit web interface calling PL/SQL packages
└── reports/
    ├── analytics_summary.json
    ├── 29637_MUHIRE_Daddy_Final_Report.pdf
    └── charts/                        # Generated analytical PNG charts (Q1-Q5)
```

---

## 3. Setup & Execution Guide

### A. Start Local Oracle Database (Docker)
```powershell
docker run -d --name oracle-free -p 1521:1521 -e ORACLE_PASSWORD=Energy2026 -e APP_USER=energy_app -e APP_USER_PASSWORD=Energy2026 gvenzl/oracle-free:23-slim
```

### B. Install Python Dependencies
```powershell
pip install -r requirements.txt
```

### C. Deploy Schema, PL/SQL Packages, Load Data & Run Tests
```powershell
python scripts/setup_oracle_and_load.py
```

### D. Run Analytics, Generate Charts & Build Final PDF Report
```powershell
python scripts/analytics_and_forecast.py
python scripts/generate_report_pdf.py
```

### E. Launch Option A Web App (with the AI assistant)
```powershell
streamlit run app/streamlit_app.py      # or double-click run_app.bat
```
The app uses live Oracle when port 1521 answers and otherwise an embedded SQLite twin (same tables, views, triggers and
rules), so it always runs. Ollama is **optional**: with it the assistant adds natural wording and answers unusual questions;
without it the built-in engine still answers every supported question from the data. Any model works
(`OLLAMA_MODEL=qwen2.5:3b`); if unset, the best installed model is picked automatically.

### F. Run the automated checks
```powershell
python scripts/test_system.py
```
Runs on a temporary copy of the embedded database (never touches your data).

---

## 3b. The AI assistant ("Ask Your System")
Pipeline: *guards* (greetings, help, write attempts, prompt-injection) → *intent router* (rules; optional LLM picks from a
closed list) → *parameterised SQL over `VW_*` views only* → *deterministic answer* computed from the rows → optional LLM
re-phrasing that is **accepted only if every number in it exists in the data**.

| Requirement | How it is met |
|---|---|
| Reads only from views | closed catalogue of queries + tokenising validator (no comments, quotes, comma-joins, non-allow-listed tables); on the embedded DB the query runs in a private in-memory copy that contains *only* the views |
| Never changes data | validator blocks all DML/DDL; the sandbox authoriser denies every non-read action; Oracle mode can use the SELECT-only `assistant_ro` user |
| Never invents information | numbers come from query results; LLM wording is rejected if it contains any number not in the data; unknown topics get a polite "can't answer" |
| Works without an LLM | rules engine covers the 5 proposal questions + EV/solar, behavior groups, tariffs, bill calculator, alerts, ETL, customer lookup |
| Multi-turn | "what about winter?", "top 3", "and customer 10108?" reuse the previous topic |

---

## 3c. Honest verification status
* **Verified here (executed):** embedded database rules + triggers, the web app (headless browser walk-through of every tab,
  role errors, forms), the assistant (rules engine, SQL safety, fake-Ollama LLM paths) - `python scripts/test_system.py` → 18/18.
* **Not executed here:** the Oracle scripts (`sql/*.sql`, incl. the new `08`/`09`) and a real Ollama model - no Oracle/Ollama
  was available in the build environment. Run step C and the PL/SQL suite (`07_verification_tests.sql`) on your Oracle container.
* Dataset note: the 15,000 rows are a sample (~20 readings per household), so per-household month-end forecasts rest on few
  observed days; the assistant says so alongside every forecast.

---

## 4. Key Analytical Findings & EOM Forecast (15,000 Rows, 750 Customers)
1. **Evening Peak & Behavior Concentration**: Peak hourly average occurs at **21:00 (`2.4495 kWh/hr`)** vs lowest at **16:00 (`1.7138 kWh/hr`)**. `Peak_Intensive_Usage` customers average `3.3225 kWh/hr` vs `1.2621 kWh/hr` for `Low_Usage`.
2. **EV Charging Drives Extreme Hourly Spikes**: EV-owning households average `2.5090 kWh/hr` vs `1.9414 kWh/hr` without EV (`+29.2%`), and **100% of readings above `6.0 kWh` (26 events, max `9.379 kWh`)** occur during EV charging.
3. **Seasonal Demand & Daily >40% Anomalies**: Summer has the highest total demand (`10,092.3 kWh`) while Winter has the highest mean hourly demand (`2.104 kWh/hr`). Across the grid, **1,735 daily events** exceeded a household's historical moving average by >40%.
4. **End-of-Month Forecast (`2025-01` Day-15 Cutoff)**: Against actual EOM `1,571.75 kWh`, **Moving Average** projected `1,579.03 kWh` (`0.46%` error) and **Linear Regression** projected `1,583.24 kWh` (`0.73%` error).

## 🎥 Project Demonstration Video

Watch the full demonstration of the Household Electricity Consumption and Bill Forecasting System.

[▶ WATCH PROJECT DEMONSTRATION](https://drive.google.com/file/d/1aZgwq8Hh2W4C9GPxrhQi_efWWMdWWBNR/view?usp=sharing)

The video demonstrates the system, its database functionality, data loading, validation, and reporting.


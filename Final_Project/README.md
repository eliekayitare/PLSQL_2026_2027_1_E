#  Kigali Medicine & Vaccine Tracking System (Kigali MedTrack)

**Course:** INSY 8311 — Database Development with PL/SQL  
**Student:** Senga Samuel Beni | **Student ID:** 24002 | **Group:** E   
**Database Engine:** Oracle Database 21c Express Edition (`XEPDB1`)  

---

## 1. Problem Statement & Motivation

Across Kigali City (**Gasabo**, **Kicukiro**, and **Nyarugenge** districts), patients and international travelers face delays, unnecessary transport expenses, and frustration when searching for specialized medicines and travel vaccines because pharmacy stock records are decentralized and offline.

* **Real-World Motivation:** A Kigali resident needed a **Chickenpox (Varicella)** vaccine shot for a visa application. After finding it out of stock at the nearest pharmacy, he traveled blindly across multiple sectors of Kigali—losing productive hours and spending significant transport money without locating an available dose.
* **The Solution:** **Kigali MedTrack** centralizes verified Rwanda FDA pharmacy inventories and vaccine cold-chain storage (`2°C–8°C`) inside Oracle Database 21c, enforcing all business rules in PL/SQL and providing a thin Streamlit locator (`Python/app.py`) that ranks the nearest verified pharmacy with confirmed stock, exact district/sector/street location, GPS directions, and unit pricing in Rwandan Francs (RWF).

---

## 2. Repository Architecture

```text
Final_Project/
├── Data/
│   ├── kigali_pharmacies .csv                                  # Licensed Kigali pharmacies (Rwanda FDA)
│   └── rwandafda_medicines.csv                                 # Registered human medicines & vaccines (Rwanda FDA)
├── Proposal/
│   └── Kigali_MedTrack_Project_Proposal.docx                   # Formal Phase 1 project proposal
├── Python/
│   ├── app.py                                                  # Lightweight Streamlit Thin UI (Patient Locator & Governance)
│   ├── kigali_medtrack_analytics.py                            # Read-only BI analytics & stock depletion forecasting
│   ├── kigali_medtrack_analytics.ipynb                         # Executable Jupyter Notebook with visualizations
│   └── kigali_medtrack_dashboard.png                           # 4-panel executive analytical dashboard chart
├── Report/
│   ├── Kigali_MedTrack_Short_Project_Report_Clean.docx         # Final project report (Word document)
│   └── Kigali_MedTrack_Short_Project_Report_Clean.pdf          # Final project report (PDF submission)
├── SQL/
│   ├── 01_schema_ddl.sql                                       # 14 normalized tables, constraints & indexes
│   ├── 02_etl_pipeline.sql                                     # Staging tables, quarantine & BULK COLLECT/FORALL ETL
│   ├── 03_business_rules_pkg.sql                               # Constants, RBAC security, Haversine GPS & business rules
│   ├── 04_triggers_and_audit.sql                               # 5 automated triggers, AUDIT_LOG & analytical views
│   └── 05_security_and_analytics.sql                           # Least-privilege KIGALI_AI_READER grants & BI queries
├── screenshots/
│   ├── 01_schema_verification.png
│   ├── 02_etl_quarantine.png
│   ├── 03_packages_compiled.png
│   ├── 04_triggers_verified.png
│   └── 05_streamlit_portal.png
└── README.md
```

---

## 3. Database Design & Physical Schema (`SQL/01_schema_ddl.sql`)

The physical schema implements **14 normalized tables** (`DISTRICTS`, `SECTORS`, `ROLES`, `USERS`, `PATIENTS`, `PHARMACIES`, `MEDICINES`, `VACCINES`, `INVENTORY`, `VACCINE_INVENTORY`, `STOCK_MOVEMENTS`, `AVAILABILITY_REQUESTS`, `RESERVATIONS`, and `NOTIFICATIONS`) with primary keys, foreign keys, unique constraints, and domain check constraints.

![Database Schema Verification](screenshots/01_schema_verification.png)
*Figure 1: Verification of all 14 normalized tables and integrity constraints in Oracle SQL Developer(screenshoot_pdf).*

---

## 4. Non-Destructive Data Cleaning & ETL Pipeline (`SQL/02_etl_pipeline.sql`)

Real Rwanda FDA datasets and **10,800 historical inventory/movement records** are ingested into staging tables (`STG_PHARMACIES`, `STG_MEDICINES`, `STG_INVENTORY_MOVEMENTS`) and processed via `PKG_KIGALI_ETL` using explicit cursors, `BULK COLLECT`, and `FORALL`:
* **Standardization:** Normalizes sector spelling variants (`Niboyi` → `Niboye`) and dosage form typos (`TABLES` → `TABLETS`, `INJETION` → `INJECTION`, `INTRAVEOUS INFUSION` → `INTRAVENOUS INFUSION`).
* **Quarantine (`ETL_REJECTED_RECORDS`):** Isolates dirty rows (negative quantities, expired batches, duplicate licenses, out-of-Kigali GPS coordinates, and expired marketing authorizations) without aborting valid data loads, resulting in **10,082 clean inventory movements** across **30 verified pharmacies** and **98 active medicines**.

![ETL Quarantine Audit](screenshots/02_etl_quarantine.png)
*Figure 2: Non-destructive ETL quarantine audit categorizing rejected records in `ETL_REJECTED_RECORDS`(screenshoot_pdf).*

---

## 5. PL/SQL Business Rules, Triggers & Least-Privilege Security (`SQL/03`–`05`)

* **PL/SQL Packages (`SQL/03_business_rules_pkg.sql`):** `PKG_MEDTRACK_CONSTANTS` isolates thresholds and custom error codes (`-20001` to `-20011`), `PKG_MEDTRACK_SECURITY` enforces active account and role checks, and `PKG_MEDTRACK_OPS` implements the Haversine GPS distance function (`calc_distance_km`), pharmacy verification, stock dispensing, cold-chain logging, and prescription-verified reservations.
* **Automated Triggers (`SQL/04_triggers_and_audit.sql`):** Five row-level triggers (`TRG_INVENTORY_STATUS_BEFORE`, `TRG_INVENTORY_MOVEMENT_AFTER`, `TRG_VAX_COLDCHAIN_AFTER`, `TRG_AUDIT_PHARMACIES`, `TRG_AUDIT_RESERVATIONS`) automatically derive `AVAILABLE`, `LOW_STOCK`, `OUT_OF_STOCK`, and `EXPIRED` statuses, populate `AUDIT_LOG`, and generate `CRITICAL` cold-chain alerts.
* **Least-Privilege Isolation (`SQL/05_security_and_analytics.sql`):** External BI and Python tools connect as `KIGALI_AI_READER` (`0M` tablespace quota), restricted exclusively to `SELECT` on 3 analytical views (`VW_KIGALI_STOCK_SUMMARY`, `VW_VACCINE_COLDCHAIN_STATUS`, `VW_MONTHLY_MOVEMENT_TRENDS`) while blocked (`ORA-00942`) from base tables.

![PL/SQL Packages Compilation](screenshots/03_packages_compiled.png)
*Figure 3: Clean compilation of `PKG_MEDTRACK_CONSTANTS`, `PKG_MEDTRACK_SECURITY`, and `PKG_MEDTRACK_OPS`(screenshoot_pdf).*

![Triggers and Audit Verification](screenshots/04_triggers_verified.png)
*Figure 4: Verification of all 5 automated governance triggers in Oracle Database 21c(screenshoot_pdf).*

---

## 6. Key Analytical Results, 3 Findings & Depletion Prediction

Executing `Python/kigali_medtrack_analytics.py` under `KIGALI_AI_READER` across **7,259 verified stock rows** and **1,002,573 net available units** yields three core findings and a stock depletion forecast (detailed in `Report/`):

1. **Geographic Concentration in Gasabo:** Gasabo holds **45.29%** of Kigali's medicine supply (`454,062` units across `14` verified pharmacies, valued at `381,678,140 RWF`), followed by Kicukiro (**37.09%**, `371,868` units across `11` pharmacies) and Nyarugenge (**17.62%**, `176,643` units across `5` pharmacies).
2. **Active Cold-Chain Temperature Excursions:** Across **41 cold-chain vaccine batches** (`3,290` vials), **5 batches (350 vials, or 10.6%)** recorded temperatures above the `2°C–8°C` safety threshold (`3` in Gasabo, `1` in Kicukiro, `1` in Nyarugenge), automatically triggering `EXCURSION_ALERT` quarantine flags.
3. **High-Velocity Turnover & 85.1-Day Depletion Forecast:** Across **10,082 ledger transactions** (`3,438` dispenses, `3,437` adjustments, `3,207` receipts), top-moving essential medicines (`Trofentyl 2 ml`, `SEDAFOL`, `Ethambutol Dispersible 100mg`, `Dolutegravir/Lamivudine/TDF`, `Amoxicillin & Clavulanic 625mg`) average `839.7–850.5` units/day in demand, projecting **85.1 days of remaining supply** before mandatory reorder replenishment at the 60-day mark.

![Executive Analytics Dashboard](Python/kigali_medtrack_dashboard.png)
*Figure 5: 4-panel Kigali MedTrack executive dashboard generated from read-only analytical views(screenshoot_pdf).*

---

## 7. Thin UI & Live Governance Portal (`Python/app.py`)

![Streamlit Patient Locator & Governance Portal](screenshots/05_streamlit_portal.png)
*Figure 6: Streamlit Thin UI showing nearest-pharmacy distance, exact location, unit pricing (RWF), cold-chain monitor, and live session context switcher(screenshoot_pdf).*

### How to Run Locally
1. Execute `SQL/01_schema_ddl.sql` through `SQL/05_security_and_analytics.sql` sequentially in Oracle SQL Developer (`XEPDB1`).
2. Run the read-only analytics pipeline:
   ```bash
   python Python/kigali_medtrack_analytics.py
   ```
3. Launch the Streamlit web portal:
   ```bash
   python -m streamlit run Python/app.py
   ```
# CAQHAS: China Urban Air Quality & Respiratory Health Alert System

**Course:** INSY 8311 Database Development with PL/SQL  
**Student:** Ikaze Regis  
**Student ID:** 28757  
**Group:** E  
**Branch:** `28757_Ikaze_Regis_finalproject`

---

## 1. Project Overview & Problem Statement
Rapid urbanization in China has led to severe air pollution, triggering high rates of respiratory illnesses. Citizens lack real-time, localized health warnings, and environmental agencies struggle to analyze massive amounts of raw pollution data.

**CAQHAS** solves this by providing a fully automated database system and web dashboard. It cleans real-time API data, enforces strict security rules, predicts future pollution levels using Machine Learning and PL/SQL, and automatically warns citizens and environmental officers when the air becomes dangerous.

---

## 2. Users and Roles (Role-Based Access Control)
The system serves three distinct users, each with specific permissions enforced by PL/SQL:
1.  **Citizen:** Can view real-time AQI levels, check health alerts, view charts, and use the AI chatbot.
2.  **Environmental Officer:** Can trigger the automated data cleaning pipeline, manage (approve/block/delete) health alerts, and generate predictions.
3.  **System Admin:** Has "God Mode". Can manage all users (add/delete/activate/deactivate), view System Health KPIs, view Audit Logs (DML and DDL), and trigger data cleaning.

---

## 3. System Architecture
*   **Database:** Oracle XE 21c (PL/SQL, Triggers, Packages, External Tables)
*   **Backend:** Python (Flask, Pandas, Scikit-Learn)
*   **Frontend:** HTML, CSS, JavaScript (Chart.js)
*   **AI:** Ollama (Llama 3 local model)

---

## 4. Core Features & Database Design
The database contains 11 related tables designed for high performance and data integrity.

### A. The Data Pipeline (ETL)
*   **Extraction:** A Python script (`download_data.py`) fetches 5 years of real air quality data (262,810 rows) from the Open-Meteo API and saves it to a local CSV file.
*   **Landing:** Oracle uses an **External Table** to read the raw CSV file directly from the hard drive.
*   **Transformation:** A PL/SQL procedure (`load_air_quality_data`) cleans the data. It rejects bad rows (like `NaN` or negative values) into the `rejected_records` table (139,531 rows rejected).
*   **Loading:** The clean rows are loaded using `BULK COLLECT` and `FORALL` into the main `air_quality_readings` table (123,280 rows).

### B. The 15 Business Rules
The rules are centralized in a PL/SQL package (`rules_pkg`) and a security package (`security_pkg`). Examples include:
*   **R03:** Only active Environmental Officers or Admins can run the data cleaning process.
*   **R08:** Citizens cannot close or modify health alerts.
*   **R13:** Inactive users are immediately blocked from logging in or performing actions.
*   **R15:** The Admin cannot delete audit logs (enforced by a database trigger).

### C. The 4 Triggers (Automatic Actions)
1.  **Cascading Alerts:** Fires when a new reading is inserted. If PM2.5 > 75 or AQI > 200, it automatically creates a "Warning" or "Emergency" alert.
2.  **Rollback Audit Trail:** Saves a JSON copy of old data into `audit_history` whenever an alert is updated.
3.  **Proactive Prediction:** Automatically issues an alert today if the database predicts dangerous AQI for tomorrow.
4.  **Role Check:** Physically blocks non-officers from approving alerts at the database level.

### D. AI & Machine Learning
*   **Predictions:** Python (Scikit-Learn) compares Linear Regression and Random Forest to predict future AQI. The database also has a native PL/SQL prediction engine (`generate_predictions_from_db`) that calculates a 7-day moving average.
*   **AI Chatbot:** A local Llama 3 model reads *only* from three Read-Only Oracle Views (`v_city_averages`, `v_worst_hours`, `v_active_alerts`). It translates plain English into SQL, but is strictly blocked from modifying data.

### E. Comprehensive Auditing
*   **DML Audit:** The `audit_history` table tracks every insert/update/delete with JSON old/new data. It uses `dbms_session.set_identifier` to capture the real application user (e.g., "Admin Boss").
*   **DDL Audit:** The `ddl_log` table tracks every schema change (CREATE, DROP) in the database.

---

## 5. Project Folder Structure
```text
PLSQL_2026_2027_1_E/
│
├── docs/                   # Final Report PDF and Documentation
│
├── python/                 # Python Backend
│   ├── app.py              # Main Flask Web Application
│   ├── download_data.py    # API Data Extractor
│   ├── predict_aqi.py      # Scikit-Learn ML Prediction Script
│   ├── templates/          # HTML files (login, register, dashboard)
│   └── static/             # CSS and JavaScript files
│
├── sql/                    # All Oracle PL/SQL Scripts (01 to 16)
│
├── screenshots/            # Screenshots of the working system
│
├── .gitignore
└── README.md
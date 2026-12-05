# CAQHAS: China Urban Air Quality & Respiratory Health Alert System

**Course:** INSY 8311 Database Development with PL/SQL
**Student:** Ikaze Regis (ID: 28757)
**Group:** E
**Branch:** `28757_Ikaze_Regis_finalproject`

## 1. Introduction
Rapid urbanization in China has led to severe air pollution, triggering high rates of respiratory illnesses. Citizens lack real-time, localized health warnings, and environmental agencies struggle to analyze massive amounts of raw pollution data. 

**CAQHAS** solves this by providing a fully automated database system and web dashboard that cleans real-time API data, predicts future pollution levels, and alerts citizens and environmental officers.

## 2. System Architecture
*   **Database:** Oracle XE 21c (PL/SQL, Triggers, Packages, External Tables)
*   **Backend:** Python (Flask, Pandas, Scikit-Learn)
*   **Frontend:** HTML, CSS, JavaScript (Chart.js)
*   **AI:** Ollama (Llama 3 local model)

## 3. Key Features
### A. Data Pipeline (ETL)
*   Downloads 5 years of real-world data from the Open-Meteo API using Python.
*   Uses an **External Table** to read the raw CSV file directly from the hard drive.
*   PL/SQL procedure cleans the data: rejects bad rows (like NaN or negative values) into a `rejected_records` table.
*   Uses `BULK COLLECT` and `FORALL` to rapidly load clean data into the `air_quality_readings` table.

### B. Business Rules & Security (PL/SQL Packages)
*   **Rule R03:** Only active Environmental Officers or Admins can clean data.
*   **Rule R08:** Citizens cannot close or modify health alerts.
*   **Rule R13:** Inactive users are blocked from logging in or performing any action.
*   **Rule R15:** The System Admin cannot delete audit logs (enforced by a trigger).

### C. Automatic Actions (Triggers)
1.  **Cascading Alerts:** Automatically creates a "Warning" or "Emergency" alert when PM2.5 or AQI crosses dangerous thresholds.
2.  **Rollback Audit Trail:** Saves a JSON copy of old data into `audit_history` whenever an alert is updated.
3.  **Proactive Prediction:** Automatically issues an alert today if the Machine Learning model predicts dangerous AQI for tomorrow.
4.  **Role Check:** Physically blocks non-officers from approving alerts at the database level.

### D. Machine Learning & AI
*   **Predictions:** Python (Scikit-Learn) compares Linear Regression and Random Forest to predict future AQI.
*   **AI Chatbot:** A local Llama 3 model reads only from Read-Only Oracle Views (`v_city_averages`, etc.) to answer user questions in plain English. It cannot modify data.

## 4. How to Run the Project

### Prerequisites
*   Oracle Database XE (running on `localhost:1521/XEPDB1`)
*   Python 3.8+
*   Ollama installed and running (`ollama run llama3`)

### Step 1: Database Setup
1.  Open SQL Developer and connect as `lecturer`.
2.  Run all SQL scripts in the `sql` folder (in numerical order).

### Step 2: Python Setup
1.  Open a terminal and navigate to the `python` folder:
    ```bash
    cd python
    pip install pandas requests flask flask-session oracledb scikit-learn matplotlib
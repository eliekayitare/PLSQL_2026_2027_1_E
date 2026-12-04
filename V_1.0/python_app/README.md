# AgriFin — Python Frontend & AI Layer
**Student:** Abumukiza Leon Christian | **ID:** 26478

---

## Architecture

```
Oracle DB (PL/SQL)
  ├── Triggers (BR1–BR6)          ← all business rules enforced here
  ├── agrifin_utils_pkg            ← pr_submit_harvest, pr_apply_loan
  ├── Views (vw_farmer_harvests, vw_pending_loan_review, …)
  └── transaction_audit table      ← auto-populated by triggers

Python Layer (READ/CALL ONLY — no business logic)
  ├── db_connector.py              ← connection pool + thin wrappers
  ├── app.py                       ← Streamlit RBAC frontend
  ├── answers_and_charts.py        ← 5 proposal questions + PNG charts
  └── ai_prediction.ipynb          ← Ollama llama3 + linear regression
```

---

## Prerequisites

| Requirement | Version |
|---|---|
| Oracle XE / 21c | running on localhost:1521 |
| Python | 3.11+ |
| Ollama + llama3 | `ollama pull llama3` |

---

## 1. Oracle Setup

Run the SQL scripts in order inside SQL Developer or SQL*Plus:

```sql
@26478_Leon_Christian_Final_Project/01_schema.sql
@26478_Leon_Christian_Final_Project/02_etl.sql
@26478_Leon_Christian_Final_Project/03_agrifin_utils_pkg.sql
@26478_Leon_Christian_Final_Project/03_triggers.sql
@26478_Leon_Christian_Final_Project/04_menu.sql
```

### Create the USER_ACCOUNTS table (required for login)

```sql
CREATE TABLE user_accounts (
    user_id       NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    username      VARCHAR2(50) NOT NULL UNIQUE,
    password_hash VARCHAR2(64) NOT NULL,   -- SHA-256 hex
    role          VARCHAR2(20) NOT NULL CHECK (role IN ('FARMER','OFFICER','ADMIN')),
    farmer_id     NUMBER REFERENCES farmers(farmer_id),
    is_active     CHAR(1) DEFAULT 'Y' CHECK (is_active IN ('Y','N'))
);

-- Seed test users (password = "password123" for all)
INSERT INTO user_accounts (username, password_hash, role, farmer_id)
VALUES ('farmer1', STANDARD_HASH('password123','SHA256'), 'FARMER', 1);

INSERT INTO user_accounts (username, password_hash, role)
VALUES ('officer1', STANDARD_HASH('password123','SHA256'), 'OFFICER');

INSERT INTO user_accounts (username, password_hash, role)
VALUES ('admin1', STANDARD_HASH('password123','SHA256'), 'ADMIN');

COMMIT;
```

### Create role-based views (if not already present)

```sql
-- vw_farmer_harvests
CREATE OR REPLACE VIEW vw_farmer_harvests AS
SELECT farmer_id, harvest_id, market_name, commodity,
       quantity_kg, price_per_kg, harvest_date, status
FROM harvests;

-- vw_pending_loan_review
CREATE OR REPLACE VIEW vw_pending_loan_review AS
SELECT farmer_id, harvest_id, market_name, commodity,
       quantity_kg, price_per_kg, harvest_date, status
FROM harvests
WHERE status = 'PENDING';
```

---

## 2. Python Setup

```bash
cd python_app
pip install -r requirements.txt
```

Edit the connection string in `db_connector.py` if your Oracle config differs:

```python
DSN = oracledb.makedsn("localhost", 1521, service_name="XEPDB1")
# user="agrifin", password="agrifin123"
```

---

## 3. Run the Streamlit App

```bash
cd python_app
streamlit run app.py
```

Open http://localhost:8501

### Login credentials (seeded above)

| Username | Password | Role |
|---|---|---|
| farmer1 | password123 | FARMER |
| officer1 | password123 | OFFICER |
| admin1 | password123 | ADMIN |

---

## 4. Run Answers & Charts

```bash
cd python_app
python answers_and_charts.py
```

Exports 5 PNG files to `python_app/charts/`:

| File | Question |
|---|---|
| q1_credit_score_by_district.png | Avg credit score by district |
| q2_loan_approval_by_commodity.png | Loan approval rate per commodity |
| q3_price_alerts_by_market.png | Price deviation alerts by market |
| q4_monthly_loan_trend.png | Monthly loan disbursement trend |
| q5_top_commodities_by_value.png | Top 10 commodities by harvest value |

---

## 5. Run AI Prediction Notebook

```bash
# Start Ollama first
ollama serve
ollama pull llama3

# Then open the notebook
cd python_app
jupyter notebook ai_prediction.ipynb
```

Run all cells. The notebook:
1. Queries `clean_wfp_prices` from Oracle for maize history
2. Fits a `LinearRegression` model
3. Sends last 12 months + predictions to `llama3` for narrative analysis
4. Exports `charts/ai_maize_prediction_q1_2027.png`

---

## How Triggers Are Demonstrated in the UI

| Trigger | How it fires visually |
|---|---|
| `trg_check_farmer_active_harvest` (BR1) | Submit Harvest form shows `ORA-20001` banner if farmer INACTIVE |
| `trg_validate_harvest_price` (BR2) | Harvest auto-set to PENDING; alert appears in Officer dashboard |
| `trg_enforce_loan_limit` (BR3) | Loan form shows `ORA-20002` with exact RWF limit |
| `trg_set_interest_rate` (BR4) | Loan history table shows auto-calculated rate |
| `trg_audit_all_changes` (BR5) | Admin Audit Trail tab shows every INSERT/UPDATE/DELETE |
| `trg_update_credit_score` (BR6) | Credit Score metric updates after repayment |

---

## File Structure

```
python_app/
├── app.py                  Streamlit RBAC frontend
├── db_connector.py         Oracle connection + PL/SQL wrappers
├── answers_and_charts.py   5 proposal questions + charts
├── ai_prediction.ipynb     Ollama llama3 price prediction
├── requirements.txt        Python dependencies
└── charts/                 Generated PNG exports
```

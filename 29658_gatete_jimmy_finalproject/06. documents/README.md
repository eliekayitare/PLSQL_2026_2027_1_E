
# National Public Education Enrollment & Resource Allocation System

An Oracle 21c XE database application with PL/SQL business logic, automated triggers, 2-method enrollment forecasting (`BULK COLLECT` + `FORALL`), Matplotlib visualizations, and a read-only AI chat interface.

---

## 2.Project Structure

```text
project/
├── system.sql                  # Schema DDL, packages, triggers, views, and verification block
├── load_staging.py             # ETL script loading raw CSV data into staging/core tables
├── system_insights_and_qa.py   # Generates Matplotlib PNG charts, 3 findings, and CLI Q&A check
├── web_chat.py                 # Browser-based read-only database AI chat box (port 8050)
├── enrollment_by_region.png    # Generated chart: Top regions by enrollment
├── textbook_shortfalls.png     # Generated chart: Top schools by textbook shortfall
├── forecast_comparison.png     # Generated chart: Moving Average vs. Linear Regression forecast
├── project_report.md           # Technical report & rubric verification summary
└── README.md                   # Setup and usage guide

## 2. Database Architecture & Core Objects
* **Normalized Schema (`EDUCATION`):**
  * **Reference & Master Tables:** `REGIONS`, `SCHOOLS`, `GRADE_LEVELS`, `ACADEMIC_YEARS`, `USERS`
  * **Transactional & Operational Tables:** `ENROLLMENTS`, `TEXTBOOK_ALLOCATIONS`, `STAFFING_RECORDS`, `ALERTS_AND_BUDGETS`
  * **Governance & Staging Tables:** `AUDIT_LOG`, `STG_EDUCATION_RAW`, `REJECTED_ROWS`
* **PL/SQL Packages & Functions:**
  * `PKG_EDU_SYSTEM`: Core transactional APIs (`RECORD_ENROLLMENT`, `ALLOCATE_TEXTBOOKS`) enforcing role validation, business invariants, and custom application exceptions (`-20001` through `-20005`).
  * `PKG_EDU_ACTIONS`: Operational interface and batch forecasting package (`SHOW_DASHBOARD_SUMMARY`, `UI_RECORD_ENROLLMENT`, `UI_ALLOCATE_TEXTBOOKS`, and `GENERATE_FORECAST_WARNINGS`).
  * `FN_QA_ANSWER`: Read-only PL/SQL helper function querying executive KPI views.

---

## 3. Rubric Compliance & Technical Implementation

### 3.1 Automatic Actions via Database Triggers (4+ Distinct Rules)
1. **`TRG_ENR_HIGH_ENROLLMENT_ALERT`:** Automatically generates an enrollment threshold alert in `ALERTS_AND_BUDGETS` when recorded enrollment crosses configured limits.
2. **`TRG_TEXTBOOK_SHORTFALL_ALERT`:** Automatically detects textbook deficits (`books_requested > books_allocated`) and logs a resource shortfall alert.
3. **`TRG_ALERT_BUDGET_ADJ_CHECK`:** Enforces budget adjustment integrity rules on `ALERTS_AND_BUDGETS`.
4. **`TRG_BOOK_DEFAULTS_CALC`:** Automatically sets `ALLOCATION_DATE` to `TRUNC(SYSDATE)` when omitted, normalizes `NULL` `BOOKS_ALLOCATED` to `0`, and blocks negative allocations (`ORA-20012`).

### 3.2 Complete Audit History (`AUDIT_LOG` & `TRG_ENROLLMENTS_AUDIT`)
* Every `INSERT`, `UPDATE`, and `DELETE` operation on critical tables is recorded in `AUDIT_LOG` with:
  * **Who:** `ACTOR_USER_ID`
  * **What:** `TABLE_NAME`, `ACTION_TYPE`, `RECORD_PK`, `OLD_VALUE`, and `NEW_VALUE`
  * **When:** `CHANGED_AT` (`TIMESTAMP`)

### 3.3 Analytics, Visualizations & Key Findings (`system_insights_and_qa.py`)
Analytical views (`VW_ENROLLMENT_TRENDS`, `VW_RESOURCE_ALERTS_SUMMARY`, `VW_ENROLLMENT_FORECAST_2METHODS`, and `VW_QA_EXECUTIVE_SNAPSHOT`) power three generated charts (`enrollment_by_region.png`, `textbook_shortfalls.png`, and `forecast_comparison.png`):
* **Finding 1 — Enrollment & Attendance:** Tracks total recorded student enrollment alongside average attendance rates across regions and academic years.
* **Finding 2 — Textbook Shortfalls & Alert Pressure:** Identifies schools with the highest textbook deficits (`books_requested - books_allocated`) and aggregates total triggered alerts and budget adjustments.
* **Finding 3 — Two-Method Forecast Comparison:** Contrasts short-term smoothing (**3-Period Moving Average**) against trend-extrapolated demand (**Linear Regression** via `REGR_SLOPE` and `REGR_INTERCEPT`).

### 3.4 Two-Method Forecasting & Automated Bulk Warnings
* `VW_ENROLLMENT_FORECAST_2METHODS` computes both **3-Period Moving Average** and **Linear Regression** projections per school, grade, and academic year.
* `PKG_EDU_ACTIONS.GENERATE_FORECAST_WARNINGS` opens an explicit `CURSOR` on `VW_ENROLLMENT_FORECAST_2METHODS`, loads qualifying high-demand rows via `BULK COLLECT`, and batch-inserts `FORECAST_SURGE_WARNING` records (`HIGH` severity with computed `BUDGET_ADJUSTMENT`) into `ALERTS_AND_BUDGETS` using `FORALL`.

### 3.5 Read-Only "Ask Your System" AI Chat Box (`web_chat.py`)
* Provides a browser-based chat interface (`http://127.0.0.1:8050`) that answers natural-language questions about tables, views, columns, triggers, procedures, row counts, and year-specific statistics.
* **Strict Read-Only Safeguards:** Executes every query inside `SET TRANSACTION READ ONLY`, blocks all DML/DDL keywords (`INSERT`, `UPDATE`, `DELETE`, `DROP`, `ALTER`, `EXEC`), restricts object access strictly to schema tables/views and `USER_*` catalog views, and returns `"Not found in database."` whenever requested records or years do not exist.
* Integrates with local **Ollama** (`http://localhost:11434/api/chat`) for natural-language SQL translation while retaining a deterministic read-only query engine offline.

---

## 4. Verification & Test Summary
* **PL/SQL Action & Error Tests:** Executed `PKG_EDU_ACTIONS` procedures in Oracle SQL Developer; valid enrollment and textbook actions committed cleanly and logged to `AUDIT_LOG`, while invalid allocations (`books_allocated > books_requested`) were blocked with `ORA-20003`.
* **Bulk Forecast Warning Test:** `PKG_EDU_ACTIONS.GENERATE_FORECAST_WARNINGS(p_threshold => 100)` batch-inserted `150` `FORECAST_SURGE_WARNING` rows via `BULK COLLECT` + `FORALL`.
* **Visual & Chat Box Tests:** Confirmed generation of `enrollment_by_region.png`, `textbook_shortfalls.png`, and `forecast_comparison.png`, and verified read-only query responses and missing-data handling in `web_chat.py`.
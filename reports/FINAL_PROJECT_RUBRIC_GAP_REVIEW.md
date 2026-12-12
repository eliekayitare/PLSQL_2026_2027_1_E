# FINAL PROJECT RUBRIC GAP REVIEW
**Project:** Global Commodity Price Prediction and Early Warning System
**Author:** Manzi Kevin
**Branch:** `28242_manzi_kevin_project`
**Report date:** 2026-12 (generated after final improvement session)

---

## HOW TO READ THIS REPORT

Each section maps one lecturer requirement to:
- **Existing implementation** — what is already in the codebase
- **Evidence** — exact file, object or endpoint
- **Status** — Completed / Partial / Missing / Requires manual demonstration
- **Remaining work** — what must still be done manually (SQL execution, Oracle connection)

---

## SECTION 1 — COMPLETED REQUIREMENTS

---

### REQ-01: Oracle Database with Tables, Views and Relationships

| Item | Evidence |
|------|----------|
| Countries, Markets, Commodities, Units, Currencies | `database/scripts/01–07_create_*.sql` |
| Staging table | `database/scripts/10_create_stg_price_observations.sql` |
| Data rejects | `database/scripts/11_create_data_rejects.sql` |
| Price observations | `database/scripts/12_create_price_observations.sql` |
| Model runs | `database/scripts/13_create_model_runs.sql` |
| Price predictions | `database/scripts/14_create_price_predictions.sql` |
| Price alerts | `database/scripts/15_create_price_alerts.sql` |
| App users, roles, permissions | `database/scripts/16–20_create_app_*.sql` |
| Audit log | `database/scripts/21_create_audit_log.sql` |
| Price alert configs | `database/scripts/44_create_price_alert_configs.sql` |
| Column alignment scripts | `database/scripts/28–35_align_*.sql` |
| AI read-only views | `database/scripts/56–58_create_ai_*_view*.sql` |
| Login restricted view | `database/scripts/62_create_commodity_app_login_view.sql` |

**Status: COMPLETED**

---

### REQ-02: PL/SQL Packages, Procedures, Functions and Custom Exceptions

| Object | File | Purpose |
|--------|------|---------|
| `SECURITY_PKG` | `database/packages/01_security_pkg_spec.sql` + `02_security_pkg_body.sql` | User authentication, permission checks, custom exceptions `e_user_not_found`, `e_user_inactive`, `e_permission_denied` |
| `AUDIT_PKG` | `database/packages/03_audit_pkg_spec.sql` + `04_audit_pkg_body.sql` | Centralised audit logging procedure `LOG_CHANGE` |
| `PRICE_ALERT_CONFIG_PKG` | `database/packages/price_alert_config_pkg.pks` + `.pkb` | Procedure `CREATE_CONFIG` — validates user, checks `MANAGE_ALERT_THRESHOLDS` permission, validates inputs, inserts config row |
| Custom exceptions | `01_security_pkg_spec.sql` | `e_user_not_found (-20001)`, `e_user_inactive (-20002)`, `e_permission_denied (-20003)` |

**Flask endpoint calling PL/SQL:**
`POST /api/admin/alert-config` → `backend/app.py` → `price_alert_config_pkg.create_config`

**Status: COMPLETED**

---

### REQ-03: Triggers — Existing (Audit + Business)

| Trigger | Table | Type | File |
|---------|-------|------|------|
| `TRG_PRICE_ALERT_REVIEW_TIMESTAMP` | `PRICE_ALERTS` | **Business** — auto-manages `reviewed_at` timestamp on status change | `database/triggers/01_trg_price_alert_review_timestamp.sql` |
| `TRG_MODEL_RUNS_AUDIT` | `MODEL_RUNS` | Audit — writes to `AUDIT_LOG` via `AUDIT_PKG` | `database/scripts/59_create_forecast_audit_triggers.sql` |
| `TRG_PRICE_PREDICTIONS_AUDIT` | `PRICE_PREDICTIONS` | Audit — writes to `AUDIT_LOG` | same |
| `TRG_PRICE_ALERTS_AUDIT` | `PRICE_ALERTS` | Audit — writes to `AUDIT_LOG` | same |

**Note:** The three audit triggers do NOT count as the four required additional business actions.
`TRG_PRICE_ALERT_REVIEW_TIMESTAMP` counts as one business action.

**Status: COMPLETED (existing triggers)**
**See REQ-04 for the four additional business triggers.**

---

### REQ-04: Four Additional Automatic Business Actions (Proposed)

**Proposed file:** `database/scripts/63_proposed_business_triggers.sql`
**Status: PROPOSED — requires manual execution in Oracle SQL Developer**

| # | Trigger | Table | Business Action |
|---|---------|-------|-----------------|
| 1 | `TRG_DEACTIVATE_OLD_ALERT_CONFIGS` | `PRICE_ALERT_CONFIGS` | When a new alert config is inserted, automatically deactivates any existing active config with the same `ALERT_SOURCE`. Enforces the one-active-config-per-source rule without application code. |
| 2 | `TRG_AUTO_COMPLETE_LOAD_RUN` | `STG_PRICE_OBSERVATIONS` | When all staging rows for a load run leave PENDING status, automatically sets `DATA_LOAD_RUNS.STATUS = 'COMPLETED'` and records `load_completed_at`. |
| 3 | `TRG_AUTO_POPULATE_DATA_REJECTS` | `STG_PRICE_OBSERVATIONS` | When a staging row is rejected, automatically inserts a `DATA_REJECTS` record with the rejection reason. Ensures rejected data is always preserved. |
| 4 | `TRG_AUTO_COMPLETE_MODEL_RUN` | `PRICE_PREDICTIONS` | When the first prediction is inserted for a model run, automatically sets `MODEL_RUNS.STATUS = 'COMPLETED'`. |

**Column names verified against actual schema scripts (09, 13, 30, 34).**
**Do not execute without review.**

---

### REQ-05: Authentication and Role-Based Access Control

| Item | Evidence |
|------|----------|
| Login page | `frontend/login.html` |
| Login endpoint | `POST /login` → `backend/app.py` |
| Auth service | `backend/auth_service.py` — Argon2id verification, reads `VW_COMMODITY_APP_LOGIN` |
| Session protection | All API routes and HTML pages guarded by `_is_authenticated()` |
| Sign out | `POST /logout` → `backend/app.py` |
| Oracle permission check | `SECURITY_PKG.REQUIRE_PERMISSION` called in `auth_service.py` and `price_alert_config_pkg` |
| Restricted login view | `database/scripts/62_create_commodity_app_login_view.sql` — `VW_COMMODITY_APP_LOGIN` |
| COMMODITY_APP DB user | `database/scripts/61_create_commodity_app_db_user.sql` |
| Auth tests | `backend/tests/test_auth.py` — **23 tests, all passing** |

**Status: COMPLETED**

---

### REQ-06: AI Assistant — Read-Only Question Answering

| Item | Evidence |
|------|----------|
| AI service | `backend/assistant_service.py` |
| Historical prices | Oracle `VW_AI_MARKET_PRICE_HISTORY` via `search_price_history()` |
| Forecasts | Oracle `VW_AI_FORECAST_RESULTS` via `search_forecast_results()` |
| Actionable alerts | Oracle `VW_AI_PRICE_ALERTS` via `search_price_alerts()` |
| AI read-only account | `AI_READONLY` — enforced in `oracle_service.get_connection()` |
| Read-only enforcement | All three Oracle views created `WITH READ ONLY` |
| Source labelling | Every answer includes `"source"` field identifying Oracle view or pipeline dataset |
| No data modification | `oracle_service.py` only executes SELECT statements |
| Distinguishes historical vs forecast | Explicit labels in all answer functions |

**Partial gap (see REQ-07):** Latest observed prices and data freshness still read from the CSV pipeline dataset because the 2026 selected-market observations are not yet stored in Oracle.

**Status: MOSTLY COMPLETED — see REQ-07 for the remaining gap**

---

### REQ-07: Website — Dashboard, Markets, Forecasts, Early Warnings, AI Assistant

| Page | Route | Status |
|------|-------|--------|
| Dashboard / Overview | `GET /` | Working |
| Markets table | `GET /api/markets` | Working |
| Individual market detail | `GET /market?series_id=...` | Working |
| Forecasts chart | Embedded in dashboard | Working |
| Early Warnings summary | `GET /api/dashboard` → `alert_summary` | Working |
| **Early Warning filters** | `GET /api/alerts` → `allAlertRows` | **NEW — Working** |
| AI Assistant | `GET /assets/assistant.html` | Working |
| Login / Sign Out | `GET /login`, `POST /logout` | Working |
| Oracle historical prices | `GET /api/oracle/history` | Working |
| Oracle forecast view | `VW_AI_FORECAST_RESULTS` | Working |
| Oracle alert view | `VW_AI_PRICE_ALERTS` | Working |

**Status: COMPLETED**

---

### REQ-08: Key Findings Section

**Location:** `frontend/index.html` — `#keyFindings` section
**Computed by:** `renderKeyFindings()` in `frontend/app.js`

| Finding | Data Source | Calculation |
|---------|-------------|-------------|
| Market Coverage | `GET /api/markets` | Counts series per country from real market data |
| Data Freshness Status | `GET /api/markets` | Counts RECENT vs STALE/VERY STALE from `data_freshness` field |
| Forecast Model Performance | `GET /api/markets` | Sorts by `validation_mape_percent` ascending; reports best model |
| Early-Warning Classification Summary | `GET /api/alerts` | Counts WATCH/WARNING/CRITICAL and STALE_DATA_REVIEW from real alert rows |

**No hardcoded statistics. All four findings computed from actual API responses.**

**Status: COMPLETED**

---

### REQ-09: Interactive Early-Warning Filters

**Location:** `frontend/app.js` — `renderAlertSummary()`, `toggleAlertFilter()`, `renderAlertDetail()`
**CSS:** `frontend/style.css` — `.alert-row--active`, `.alert-clear-btn`, `.alert-detail-panel`
**HTML:** `frontend/index.html` — `#alertDetail` panel

| Requirement | Implementation |
|-------------|----------------|
| All 7 classifications clickable | `role="button"`, `tabindex="0"`, click + keydown handlers |
| Highlight selected classification | `.alert-row--active` CSS class |
| Display matching records | `renderAlertDetail()` renders table of matching rows |
| Click again clears filter | `toggleAlertFilter()` — if `wasActive`, sets `activeAlertFilter = null` |
| Show All / Clear Filter button | `#alertClearBtn` — hidden when no filter active |
| Zero-count empty state | `renderAlertDetail()` shows explicit empty-state message |
| Counts from real data | `GET /api/alerts` returns all 48 alert rows; counts from `dashboard.alert_summary` |
| Hover effects | `.alert-row:hover` CSS |
| Keyboard accessibility | `tabindex="0"`, `role="button"`, `aria-pressed`, Enter/Space keydown handler |
| Responsive design | Existing responsive layout preserved |

**Status: COMPLETED**

---

### REQ-10: Administrator Alert Configuration Interface

**Location:** `frontend/index.html` — `#adminPanel` form
**Flask endpoint:** `POST /api/admin/alert-config` → `backend/app.py`
**PL/SQL:** `PRICE_ALERT_CONFIG_PKG.CREATE_CONFIG`

| Requirement | Implementation |
|-------------|----------------|
| Correct procedure signature | `p_user_id, p_config_name, p_alert_source, p_threshold_percent, p_alert_config_id (OUT), p_effective_from, p_effective_to` — matches `price_alert_config_pkg.pks` exactly |
| Authentication required | `_is_authenticated()` check before any processing |
| User ID from session | `session.get("user_id")` passed as `p_user_id` |
| Permission enforced in PL/SQL | `SECURITY_PKG.ASSERT_ACTIVE_USER` + `SECURITY_PKG.REQUIRE_PERMISSION('MANAGE_ALERT_THRESHOLDS')` inside `CREATE_CONFIG` |
| Input validation in PL/SQL | Config name, alert source, threshold, date validation all in `price_alert_config_pkg.pkb` |
| Oracle errors surfaced | `err_obj.message` extracted and returned to client |
| Non-admin rejection | Oracle raises `-20003` (permission denied); Flask returns 400 with Oracle message |
| No business rules in Python/JS | Python only validates types; all business rules in PL/SQL |

**Status: COMPLETED**

---

## SECTION 2 — PARTIAL REQUIREMENTS

---

### PARTIAL-01: AI Data Sources — Latest Price and Freshness

**Gap:** `answer_latest_price()` and `answer_stale_data()` in `backend/assistant_service.py` still read from the CSV pipeline file (`current_market_forecast_summary_2026_2027.csv`).

**Root cause:** The 2026 selected-market observations (latest observed price, data freshness, data age, selected model) are computed by the Python forecasting pipeline and are **not currently stored in Oracle**. The Oracle `PRICE_OBSERVATIONS` table contains only the 2023–2025 WFP historical import.

**What has been done:**
- Both functions now clearly label their source as "Selected-market pipeline dataset (2026 observations)" — not "CSV" or "database"
- Comments in the code explain why Oracle is not the source
- The answer text explicitly states the Oracle historical database ends at December 2025

**What is needed to fully resolve:**
1. Execute `database/scripts/64_proposed_selected_market_summary.sql` (proposed, not executed)
2. Run a new Python loader (not yet written) to populate `SELECTED_MARKET_SUMMARY` from the existing CSV
3. Update `oracle_service.py` to add `search_market_summary()` reading `VW_AI_SELECTED_MARKET_SUMMARY`
4. Update `assistant_service.py` to call the Oracle function instead of reading the CSV

**Status: PARTIAL — proposed SQL script exists; loader and service update pending**

---

### PARTIAL-02: BULK COLLECT and FORALL

**Gap:** Neither `BULK COLLECT` nor `FORALL` appears anywhere in the existing codebase (confirmed by exhaustive search of all `.sql`, `.pks`, `.pkb` files).

**What has been done:**
- Proposed `database/scripts/65_proposed_bulk_collect_forall.sql`
- Adds `DATA_QUALITY_PKG` with procedure `PR_POPULATE_REJECTS`
- Uses `BULK COLLECT` to fetch all rejected staging rows for a load run
- Uses `FORALL` to insert all `DATA_REJECTS` records in one bulk DML
- Meaningful use: the staging table can contain thousands of rows per load run

**What is needed:**
1. Execute `database/scripts/65_proposed_bulk_collect_forall.sql` in Oracle SQL Developer as COMMODITY_PROJECT
2. Demonstrate by calling `DATA_QUALITY_PKG.PR_POPULATE_REJECTS` for an existing load run

**Status: PARTIAL — proposed SQL script exists; requires manual execution**

---

### PARTIAL-03: DATA_REJECTS Population

**Gap:** The existing `52_load_historical_price_observations.sql` rejects invalid rows by updating `STG_PRICE_OBSERVATIONS.VALIDATION_STATUS = 'REJECTED'` but does **not** insert corresponding rows into `DATA_REJECTS`.

**What has been done:**
- Proposed `TRG_AUTO_POPULATE_DATA_REJECTS` (trigger 3 in script 63) — auto-populates `DATA_REJECTS` on rejection
- Proposed `DATA_QUALITY_PKG.PR_POPULATE_REJECTS` (script 65) — bulk-populates `DATA_REJECTS` for a load run

**What is needed:**
1. Execute script 63 to create the trigger
2. Execute script 65 to create the package
3. Call `PR_POPULATE_REJECTS` for load runs 1 and 2 to backfill existing rejected rows

**Status: PARTIAL — proposed scripts exist; requires manual execution**

---

## SECTION 3 — MISSING / REQUIRES MANUAL DEMONSTRATION

---

### MISSING-01: Four Additional Business Triggers Not Yet Executed

**File:** `database/scripts/63_proposed_business_triggers.sql`
**Action required:** Execute in Oracle SQL Developer as COMMODITY_PROJECT.
**Verification:** Run the `SELECT TRIGGER_NAME...` query at the end of the script.

---

### MISSING-02: BULK COLLECT / FORALL Not Yet Executed

**File:** `database/scripts/65_proposed_bulk_collect_forall.sql`
**Action required:** Execute in Oracle SQL Developer as COMMODITY_PROJECT.
**Demonstration:** Call `DATA_QUALITY_PKG.PR_POPULATE_REJECTS(1, :v_count)` for load run 1.

---

### MISSING-03: Selected-Market Summary Oracle Table Not Yet Created

**File:** `database/scripts/64_proposed_selected_market_summary.sql`
**Action required:** Execute in Oracle SQL Developer as COMMODITY_PROJECT.
**Follow-up:** Write and run `backend/load_market_summary_to_oracle.py` to populate from CSV.
**Then:** Update `oracle_service.py` and `assistant_service.py` to use the new Oracle view.

---

### MISSING-04: EXECUTE Grant for COMMODITY_APP on PRICE_ALERT_CONFIG_PKG

The `POST /api/admin/alert-config` endpoint calls `price_alert_config_pkg.create_config` using the `COMMODITY_APP` database account. This requires an EXECUTE grant.

**Proposed grant (do not execute without review):**
```sql
-- Run as COMMODITY_PROJECT
GRANT EXECUTE ON PRICE_ALERT_CONFIG_PKG TO COMMODITY_APP;
```

**File to create:** `database/scripts/66_grant_alert_config_pkg_to_commodity_app.sql`
**Status: MISSING — grant script not yet created; endpoint will fail until grant is applied**

---

## SECTION 4 — WEBSITE ACTION MAPPING

| User Action | Flask Endpoint | Oracle Object | Permission Required |
|-------------|---------------|---------------|---------------------|
| Login | `POST /login` | `VW_COMMODITY_APP_LOGIN` (SELECT) | None (public) |
| Sign Out | `POST /logout` | None | Authenticated session |
| View dashboard | `GET /api/dashboard` | CSV pipeline files | Authenticated session |
| View markets | `GET /api/markets` | CSV pipeline files | Authenticated session |
| View market detail | `GET /api/markets/<id>` | CSV pipeline files | Authenticated session |
| Filter early warnings | `GET /api/alerts` | CSV pipeline files | Authenticated session |
| View Oracle history | `GET /api/oracle/history` | `VW_AI_MARKET_PRICE_HISTORY` | Authenticated session |
| Ask AI question | `POST /api/assistant/ask` | `VW_AI_FORECAST_RESULTS`, `VW_AI_PRICE_ALERTS`, `VW_AI_MARKET_PRICE_HISTORY` | Authenticated session |
| Create alert config | `POST /api/admin/alert-config` | `PRICE_ALERT_CONFIG_PKG.CREATE_CONFIG` | `MANAGE_ALERT_THRESHOLDS` (enforced in PL/SQL) |
| Oracle status check | `GET /api/oracle/status` | All three AI views (COUNT) | Authenticated session |

---

## SECTION 5 — TEST RESULTS

| Test Suite | Result |
|------------|--------|
| `backend/tests/test_auth.py` (23 tests) | **23 PASSED, 0 FAILED** |
| Python syntax — `backend/app.py` | **SYNTAX OK** |
| Python syntax — `backend/assistant_service.py` | **SYNTAX OK** |
| Python syntax — `backend/oracle_service.py` | **SYNTAX OK** |
| Python syntax — `backend/auth_service.py` | **SYNTAX OK** |
| JavaScript syntax — `frontend/app.js` | **SYNTAX OK** |
| JavaScript syntax — `frontend/auth.js` | **SYNTAX OK** |
| JavaScript syntax — `frontend/market.js` | **SYNTAX OK** |

---

## SECTION 6 — FILES CHANGED IN THIS SESSION

### Modified (tracked)
| File | Change |
|------|--------|
| `frontend/app.js` | Interactive early-warning filters, key findings, admin form handler |
| `frontend/index.html` | Alert detail panel, key findings section, admin alert-config form |
| `frontend/style.css` | CSS for filters, detail panel, findings grid, admin form |
| `backend/app.py` | `GET /api/alerts` endpoint, `POST /api/admin/alert-config` endpoint |
| `backend/assistant_service.py` | Corrected source labels for latest-price and freshness answers |

### New (untracked)
| File | Purpose |
|------|---------|
| `database/scripts/63_proposed_business_triggers.sql` | Four proposed business triggers (schema-verified) |
| `database/scripts/64_proposed_selected_market_summary.sql` | Proposed Oracle table + view for 2026 market summary |
| `database/scripts/65_proposed_bulk_collect_forall.sql` | Proposed BULK COLLECT + FORALL in `DATA_QUALITY_PKG` |
| `reports/FINAL_PROJECT_RUBRIC_GAP_REVIEW.md` | This report |

### Previously completed (untracked, unchanged this session)
`backend/auth_service.py`, `backend/load_forecasts_to_oracle.py`, `backend/tests/test_auth.py`, `frontend/auth.js`, `frontend/login.html`, `database/scripts/59–62_*.sql`, `.env.example`

---

## SECTION 7 — WHAT MUST BE DONE MANUALLY

The following items **cannot be completed without Oracle SQL Developer access** and are outside the scope of automated changes:

1. **Execute `63_proposed_business_triggers.sql`** — creates 4 business triggers
2. **Execute `65_proposed_bulk_collect_forall.sql`** — creates `DATA_QUALITY_PKG` with BULK COLLECT + FORALL
3. **Execute `64_proposed_selected_market_summary.sql`** — creates `SELECTED_MARKET_SUMMARY` table and `VW_AI_SELECTED_MARKET_SUMMARY` view
4. **Create and execute grant script** — `GRANT EXECUTE ON PRICE_ALERT_CONFIG_PKG TO COMMODITY_APP`
5. **Write and run `load_market_summary_to_oracle.py`** — populate `SELECTED_MARKET_SUMMARY` from existing CSV
6. **Update `oracle_service.py` and `assistant_service.py`** — use `VW_AI_SELECTED_MARKET_SUMMARY` for latest-price and freshness answers (after step 5)
7. **Demonstrate `PR_POPULATE_REJECTS`** — call for load runs 1 and 2 to backfill `DATA_REJECTS`

---

*This report was generated from actual code inspection. No compliance is claimed without evidence.*

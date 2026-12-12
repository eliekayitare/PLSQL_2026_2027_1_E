# Non-Registered Land Analysis System

## Project
Oracle/PLSQL system for Rwanda land-registration gaps, application workflow,
disputes, auditing, prediction, and a read-only AI interface.

The project uses a single real-data-shaped CSV in `Data_set/raw_land_data.csv`
and the proposal/rubric PDFs at repository root.

For the full data-flow explanation and file-by-file code map, see
[PROJECT_WALKTHROUGH.md](./PROJECT_WALKTHROUGH.md).

## Dataset evidence
- 12,000 source rows
- 13 source columns
- 11,760 unique parcel IDs
- 240 duplicate parcel IDs (240 duplicate extra rows)
- Status variants include `UNREGISTERED`, `PARTIALLY_REGISTERED`, `REGISTERED`,
  `PENDING_REG`, and dirty variants that the PL/SQL ETL normalizes or rejects.

## Live database evidence
- External CSV rows: 12,000
- Clean staging rows: 11,380
- Unique loaded parcels: 11,140
- ETL reject rows: 620
- Stored prediction rows: 39
- Live positive approval test: parcel changed to `REGISTERED`
- Live negative tests: inactive user blocked and audit update blocked

## Prerequisites
- Oracle Database XE 21c / XEPDB1
- SQLcl or SQL Developer
- Python 3.10+

## Oracle setup
1. Copy `Data_set/raw_land_data.csv` to an Oracle server directory such as
   `/u01/app/oracle/admin/XE/land_etl`.
2. Run `sql/02_etl_setup.sql` as a privileged account.
3. Run `sql/07_run_order.sql` as the development schema.
   **Warning:** this script runs `sql/00_reset_land_project.sql`, which drops
   the project tables. Use only a disposable development schema or after a
   verified backup.
4. As the development schema, compile the loader with
   `@sql/02_bulk_etl.sql`.
5. Load the data:

```sql
EXEC sp_load_land_data('LAND_DATA_2026');
```

## Security
Never commit credentials. Copy `.env.example` to `.env` and set local values.
Create the dedicated AI account outside source control and grant only
`ai_land_readonly`. The AI code is allowlisted to read-only views and cannot
submit DML.

The live `AI_LAND_ANALYST` account has private synonyms only for the five
approved `VW_AI_*` views. Direct base-table access was tested and denied.
The project assistant uses local Ollama (`OLLAMA_BASE_URL` defaults to
`http://127.0.0.1:11434`, `OLLAMA_MODEL` defaults to `llama3.2:3b`) to classify
the question into an approved topic. Python then selects a fixed query from
`Big_data/ai_chatbot.py`; the model never generates SQL and the endpoint must
remain on loopback. Install/start Ollama and pull the configured model before
asking questions. The assistant reports an error if local inference is
unavailable instead of silently switching behavior.

## Python setup
```powershell
python -m pip install -r Big_data/requirements.txt
python Big_data/profile_data.py
python Big_data/eda_and_prediction.py
python -m pytest -q Big_data/test_project.py Big_data/test_ai_chatbot.py Big_data/webapp/tests/test_app.py
python Big_data/ai_chatbot.py
```

For guided, hands-on analysis without Flask, open
`Big_data/project_analysis.ipynb` in VS Code and run its cells from top to
bottom. Install dependencies from `Big_data/requirements.txt` and select that
Python interpreter as the notebook kernel. The local CSV EDA and ML sections
do not require Oracle, Ollama, or the web app. Its final assistant cell is
optional and requires local Ollama plus the dedicated `AI_ORACLE_*` settings.
Officers and admins can also download the notebook from the web app's EDA & ML
or assistant page. Notebook results use the raw CSV and may differ from
frontend summaries, which use ETL-validated Oracle data.

Verify the local model service with `ollama list` and
`Invoke-RestMethod http://127.0.0.1:11434/api/tags`.

To refresh the ML results shown in Oracle reports and the website, run the
prediction pipeline and then merge its output using the owner connection in
`.env`:

```powershell
python Big_data/eda_and_prediction.py
python Big_data/load_predictions.py
```

## Interface options
Both official interface options are implemented. The responsive Flask website
supports role-aware dashboards,
parcel lookup, application submission/review, district dispute resolution,
reports, admin account/parameter management, and a read-only system assistant.
The PL/SQL package menu provides DBMS_OUTPUT reports and wrappers for the core
application, dispute, account, and parameter actions. Officers and admins also
have a dedicated EDA/ML page with live data-quality summaries, status and
district-gap analysis, and a comparison of the stored baseline and
linear-regression holdout errors.

### Option A: web frontend

1. As `LECTURER`, run `sql/11_web_auth_views.sql` once.
2. As `LECTURER`, run `sql/14_web_admin_dispute_views.sql` and
   `sql/15_web_eda_overview.sql`, then recompile `sql/03_business_packages.sql`.
3. As SYS in XEPDB1, create `LAND_WEB_APP` with
   `sql/13_create_web_account.sql`; choose a strong random password locally.
4. As `LECTURER`, run `sql/12_web_grants.sql`.
5. Configure `.env` from `.env.example`. The website uses `WEB_ORACLE_*`; the
   assistant uses the separate `AI_ORACLE_*` account. Do not grant the AI
   account package execution.
6. Set passwords for active application users interactively. For example:

```powershell
$env:ORACLE_USER = "LECTURER"
$env:ORACLE_PASSWORD = "<set locally>"
$env:ORACLE_DSN = "localhost:1521/XEPDB1"
python Big_data/setup_web_user.py TEST_LANDHOLDER
python Big_data/setup_web_user.py TEST_OFFICER
```

7. Launch the local-only development server:

```powershell
python Big_data/webapp/app.py
```

Open `http://127.0.0.1:5000`. Keep the server bound to localhost for
demonstration; production hosting requires HTTPS, `WEB_COOKIE_SECURE=true`,
and a persistent random `WEB_SESSION_SECRET`. Passwords are PBKDF2-hashed in
Oracle; the web account can execute only authentication/workflow packages and
select approved views. The browser never connects directly to Oracle.
PL/SQL validates workflow actions.

### Option B: PL/SQL menu
```sql
SET SERVEROUTPUT ON
@sql/10_demo_menu.sql
DECLARE
  l_admin_id users.user_id%TYPE;
BEGIN
  SELECT u.user_id INTO l_admin_id
  FROM users u JOIN roles r ON r.role_id = u.role_id
  WHERE u.username = 'TEST_ADMIN'
    AND r.role_name = 'ADMIN'
    AND u.account_status = 'ACTIVE';
  land_menu_pkg.sp_run_normal_demo(l_admin_id);
END;
/
EXEC land_menu_pkg.sp_show_gap_report;
EXEC land_menu_pkg.sp_show_application_report;
EXEC land_menu_pkg.sp_show_right_type_report;
EXEC land_menu_pkg.sp_show_dispute_report;
EXEC land_menu_pkg.sp_show_prediction_report;
EXEC land_menu_pkg.sp_show_etl_counts;
EXEC land_demo_pkg.sp_list_gap_by_district;
EXEC land_demo_pkg.sp_list_application_status;
EXEC land_demo_pkg.sp_list_right_type_gap;
EXEC land_demo_pkg.sp_run_negative_tests;
EXEC registration_pkg.sp_flag_overdue;
```

## Main SQL objects
- `01_create_schema.sql`: normalized tables, staging, rejects, audit and parameters
- `02_bulk_etl.sql`: external staging plus `BULK COLLECT` / `FORALL`-driven loading
- `03_business_packages.sql`: role, evidence, application and overdue rules
- `04_triggers.sql`: application validation, holder uniqueness, approval, audit
- `05_read_only_views.sql`: AI-safe aggregated views
- `08_ai_security.sql`: read-only AI role and grants

## Submission caveat
The PDF proposal's public-source claim must be reconciled with the actual source
URL and the provided CSV's provenance before claiming public, verifiable data.

# HEHE N'UBUSINZI

## Alcohol Consumption Monitoring and Early-Warning System in Rwanda

HEHE N'UBUSINZI is a PL/SQL-centred monitoring and analytics application for Rwanda alcohol-consumption survey data. It validates and loads staged data into Oracle, exposes controlled analytical views through a Flask API, and presents dashboards, maps, predictions, alerts, administration, and a constrained AI assistant in a React frontend.

## Project Demonstration Video

[Watch the official five-minute project demonstration](https://docs.google.com/videos/d/13y6YuDUGKY7zTPLvDmIaODX5it_8Cbt4agYhdSVX2bI/play?usp=sharing) covering website functionality and statistical analysis, practical Oracle PL/SQL trigger execution, automatic alert generation and audit logging, data loading and PL/SQL packages, role-based security, predictive analytics and Qwen AI integration, and successful verification of 11/11 business-rule tests and 8/8 rollback checks.

This repository contains the implementation, Oracle scripts, executed analytical notebook, automated tests, and project documentation. The notebook is read-only: it analyses approved Oracle views and does not recreate or modify database objects.

## Capabilities

- Oracle staging, row-level validation, normalized survey tables, audit/loading records, and geographic reference data.
- Role-aware authentication, session handling, rate limiting, district scoping, audit visibility, and administrative controls.
- Dashboard summaries, district and demographic analytics, historical trend analysis, alerts, thresholds, and transparent predictions.
- React/Vite interface with Rwanda district mapping, responsive pages, HEHE branding, dark/light theme support, and an AI assistant with retrieval, validation, and fallback controls.
- Executed analysis in [`28324_Joshua_Hirwa_Analysis.ipynb`](28324_Joshua_Hirwa_Analysis.ipynb).

## Architecture

```mermaid
flowchart LR
    S[NISR RDHS 2025\nWHO historical series] --> X[Oracle external/staging tables]
    X --> L[PL/SQL loading and validation\nrow savepoints and reject/quality flags]
    L --> D[(Oracle normalized schema\nsecurity, audit, monitoring)]
    D --> V[Read-only statistics, weighting\nand prediction views/packages]
    V --> B[Flask API\nAuth, RBAC, district scope, AI validation]
    B --> F[React/Vite frontend\nDashboard, analytics, map, alerts, admin]
    B --> N[Executed analytical notebook\naggregate inspection and findings]
    B --> O[Optional Ollama model\ncontrolled AI generation]
```

The database remains the source of truth for loading, validation, statistics, weighting, and prediction logic. The API mediates access to those results; the frontend does not connect directly to Oracle.

## Repository layout

| Path | Purpose |
| --- | --- |
| `sql/` | Ordered Oracle schema, seed, loading, security, monitoring, analytics, prediction, AI, and regression scripts |
| `backend/` | Flask API, Oracle connection pooling, authentication, dashboard/statistics services, AI routing and tests |
| `frontend/` | React/Vite application and public branding assets |
| `tests/` | Interactive/live integration and security checks that require a configured environment |
| `docs/` | Technical notes, data-source notes, reliability notes, and screenshot preparation |
| `charts/` | Existing chart/data artifacts |
| `28324_Joshua_Hirwa_Analysis.ipynb` | Executed, read-only analytical review of approved Oracle results |

## Prerequisites

- Windows PowerShell with all project files on drive `D:`.
- Python 3.12 or a compatible Python version supported by the pinned dependencies.
- Node.js and npm.
- An Oracle database reachable from the machine, with permission to run the project SQL scripts.
- Optional: a running Ollama-compatible local model if live AI generation is required.

Do not commit `.env` files or passwords. Use the supplied examples as templates and keep real credentials local.

## Installation

From the repository root:

```powershell
cd D:\PLSQL_2026_2027_1_E\Hehe_nubusinzi_Rwanda

# Existing environments may be reused; install only if the environment is absent.
py -3.12 -m venv .venv
.venv\Scripts\Activate.ps1
python -m pip install -r backend\requirements.txt

cd frontend
npm install
cd ..
```

The existing repository already includes a `.venv` and frontend dependency tree; avoid reinstalling them unnecessarily.

## Database setup

Database setup is intentionally not run by this README or by the recovery work. Run it only against the intended Oracle environment, using an account authorized by the project owner.

1. Copy `backend\.env.example` to `backend\.env` and fill in local, non-committed Oracle connection values. Configure the frontend API base using `frontend\.env.example` if the frontend is not using its default development proxy.
2. Review the scripts in `sql/` before execution. The numbered sequence begins with geography and survey tables, security/monitoring/audit tables, seeds and staging objects, loading packages, validation/alerts, management, statistics/weights, predictions, AI, web sessions, and administration.
3. Execute the applicable numbered scripts in order with SQL*Plus, SQLcl, or SQL Developer. Use the `*_verify_*` and `*_tests.sql` scripts after each relevant phase.
4. Load only approved source files through the project’s external/staging-table flow. Do not place source extracts or credentials in Git.
5. Confirm the API can reach Oracle with `GET /api/health` before starting the UI.

The live integration scripts in `tests/` prompt for passwords or read them from environment variables. They are not a substitute for reviewing the target database and should not be run against production data without authorization.

## Running the application

Start the backend in one PowerShell window:

```powershell
cd D:\PLSQL_2026_2027_1_E\Hehe_nubusinzi_Rwanda\backend
..\.venv\Scripts\python.exe app.py
```

Start the frontend in a second window:

```powershell
cd D:\PLSQL_2026_2027_1_E\Hehe_nubusinzi_Rwanda\frontend
npm run dev
```

Open the local URL printed by Vite. The Flask application binds to `127.0.0.1`; the frontend uses the API configuration/proxy defined by the project files.

For a production-style frontend build:

```powershell
cd D:\PLSQL_2026_2027_1_E\Hehe_nubusinzi_Rwanda\frontend
npm run build
npm run preview
```

## Analytical findings

These findings are copied from the executed notebook output and are deliberately described as sample or model results, not clinical or population claims:

- The approved analytical sample contains 20,164 records; 5,565 are classified as past-month drinkers, or 27.60% unweighted.
- The load received and loaded 20,831 NISR survey rows, rejected 0 rows, and retained 345 quality-flagged rows for interpretation.
- The sample covers 30 districts and 5 provinces. Gisagara has the highest reported district sample percentage in the notebook at 48.59%; district percentages are survey-sample comparisons, not official population prevalence estimates.
- The 20–29, 30–39, and 40–49 age groups are reported separately in the notebook; the 40–49 group has the highest sample percentage at 38.86%. Rural respondents are 29.63% versus 24.11% for urban respondents in the reported residence comparison.
- The historical WHO series covers 2000–2024 and is measured in litres per capita, so it must not be merged with the survey percentages. The series rises from 0.959 to 4.145 litres per capita over that period.
- For the 2025 estimate beyond the observed history, PL/SQL selects linear regression: predicted value 4.4886, MAE 0.1596, and RMSE 0.1744. This is a model estimate, not an observed 2025 measurement.

See the notebook for methodology, weighted versus unweighted interpretation, provenance, back-testing, and limitations.

## Testing

Unit tests are in `backend\test_*.py` and cover the health endpoint, authentication/session behavior, role and district authorization, AI routing, numerical and analytical fallbacks, validation, and prediction wording. Run them without changing the database:

```powershell
cd D:\PLSQL_2026_2027_1_E
.venv\Scripts\python.exe -m pytest Hehe_nubusinzi_Rwanda\backend\test_*.py
```

The scripts in tests/ are live integration/security checks. They require a running backend and configured Oracle environment; they may create test activity and must be run only when authorized. The latest automated backend authentication and AI-routing test results are documented above. The current production frontend build is the latest build for this project.

## Screenshot evidence

The 19 genuine website screenshots are stored under [docs/screenshots/](docs/screenshots/). They were organized and privacy-reviewed before inclusion. Personal account identifiers have been redacted in selected screenshots; credentials, tokens, connection strings, and database passwords are not documented.

### Authentication

![HEHE N'UBUSINZI sign-in page](docs/screenshots/01-login.png)

![Authenticated dashboard](docs/screenshots/02-dashboard.png)

### Analytics

![District analytics](docs/screenshots/03-district-analytics.png)

![Demographics analytics](docs/screenshots/04-demographics.png)

![Historical analysis](docs/screenshots/05-history.png)

![Prediction analysis](docs/screenshots/06-predictions.png)

![Rwanda district map](docs/screenshots/15-rwanda-map.png)

### Early-warning monitoring

![Alerts and warnings](docs/screenshots/07-alerts-warnings.png)

![Monitoring thresholds](docs/screenshots/10-thresholds.png)

### Role-based security

![Administration workspace](docs/screenshots/09-administration.png)

![Analyst dashboard](docs/screenshots/12-analyst-dashboard.png)

![Officer dashboard](docs/screenshots/13-officer-dashboard.png)

![Officer alerts](docs/screenshots/14-officer-alerts.png)

![Analyst alerts](docs/screenshots/18-analyst-alerts.png)

![AI scope restriction](docs/screenshots/19-ai-scope-restriction.png)

### Data loading and audit

![Audit history](docs/screenshots/11-audit-history.png)

![Data loading history](docs/screenshots/17-data-loading.png)

### AI integration

![AI assistant interface](docs/screenshots/08-ai-assistant.png)

![Qwen-generated AI response](docs/screenshots/16-ai-generated.png)

The AI assistant labels deterministic answers and validated fallbacks as **Database-generated**. These answers come directly from approved Oracle aggregate views. It labels a response as **Qwen-generated** only when local Ollama returns a response that passes the factual consistency checks; the model does not create SQL or bypass the approved views. The captured AI examples must therefore be read together with the source label shown in each screenshot.

The complete filename checklist and relative links are maintained in [docs/screenshot-capture.md](docs/screenshot-capture.md).

## Verified authentication and performance improvements

- Local Oracle DSNs use 127.0.0.1:1521/XEPDB1 for the configured application connections, while the user-facing website remains http://localhost:5173/ so browser-saved credentials continue to work.
- The measured login path was approximately 13.9 seconds at the median. The frontend now uses a bounded 45-second authentication request timeout, shows a signing-in state, disables duplicate submissions, and handles empty or non-JSON responses without exposing parser errors.
- Warm Oracle pool acquisition and simple aggregate queries were measured in the sub-millisecond range after the local DSN correction; warm dashboard database work was approximately 11–13 ms in the measured run. Password hashing iterations, authentication packages, accounts, roles, and Oracle services were not changed.
- Backend authentication tests passed for the ADMIN, ANALYST, and OFFICER response paths, logout invalidation, CSRF enforcement, rate limiting, and role/district restrictions. AI routing tests passed for deterministic database paths, Qwen routing, validation, and fallback behavior.
- The launcher keeps the existing Oracle/Ollama/Flask/Vite architecture, requires successful HTTP readiness responses, bounds listener status checks, and opens http://localhost:5173/.
## Security and privacy

- Keep `.env`, passwords, tokens, source extracts, and database connection details out of Git.
- Use the role and district controls provided by the application; do not bypass API authorization from the browser.
- Treat AI output as a constrained explanation layer. It is not a clinical diagnosis and should not be used to infer individual causation.
- The notebook and analytical endpoints use aggregate views and preserve the project’s privacy boundary.

## Project status

The implementation, executed notebook, SQL scripts, frontend build artifacts, and technical documentation are present in the workspace. The 19-image website evidence set is captured and privacy-reviewed. Database setup and live integration checks remain environment-dependent actions; the current production frontend build is the latest build for this project.


## One-click Windows startup

Double-click [`START_HEHE.bat`](START_HEHE.bat) in the project root. It checks Oracle XE/XEPDB1, starts local-only Ollama with models under `D:\Ollama\models`, verifies `qwen2.5:1.5b`, starts the existing Flask virtual environment and Vite frontend, waits for both health endpoints, and opens `http://localhost:5173/`.

The launcher keeps a local `.hehe-launcher-state.json` file and writes diagnostic logs under `logs\`. Opening START twice does not create duplicate services. If Oracle services are stopped, Windows may show one administrator prompt for starting those services; the launcher never asks for database passwords.

Double-click [`STOP_HEHE.bat`](STOP_HEHE.bat) to stop only processes recorded as started by the launcher. It leaves Oracle running and does not stop an Ollama process that was already running before START.

If startup is slow after a shutdown, leave the launcher open while Oracle, Ollama, Flask, and Vite complete their checks. Review `logs\backend.err.log`, `logs\frontend.err.log`, and `logs\ollama.err.log` if it reports an error. The launcher does not install dependencies, download models, or modify database objects.

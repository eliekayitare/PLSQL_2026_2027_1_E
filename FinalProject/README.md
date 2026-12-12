# SkyTrack | Smart Lost Luggage Pattern Analysis System (SLLPAS)

**SINGIZWA BENITHA | ID:27908**

**INSY 8311 final project**


SLLPAS combines an Oracle-based claim-management workflow with analysis of historical U.S. Transportation Security Administration (TSA) lost-property claims. The database design supports historical claim loading, passenger claims, staff decisions, audit history, operational rules, analytics, forecasts, and an AI question interface.

## Scope

The numbered SQL files implement the academic single-schema demonstration. They trust application user IDs supplied by the caller. Use them only in a disposable classroom schema. The website uses an independently provisioned Oracle environment with authenticated proxy accounts. **Never install the classroom packages over the website database.** They lack the web identity checks, PKG_WEB and PKG_CLAIMS.SUBMIT_CLAIM_WITH_ID.

## SkyTrack website

[The Flask application](12_web_app.py) serves a dashboard, claims workspace, analytics, predictions and an AI assistant. Oracle authenticates passengers, officers, managers and administrators. The app uses proxy connections, SQLite server-side sessions and CSRF tokens. The separately provisioned Oracle package `PKG_WEB` supplies identity, ownership-filtered claims, metrics and forecast data.

Passengers can submit and track their claims. Staff actions include assignment, notes, decisions, large-claim approval and reopening, subject to permissions and claim status. Analytics and predictions are restricted to staff. The predictions page displays stored results. Opening it does not train a model.

## Dataset and analysis

The findings document reports 190,743 historical claims from 461 airports. The analysis covers airport and airline distribution, claim outcomes, item categories, trends over time, seasonal and weekday patterns, and paid amounts. About 22% of claims have no recorded amount; they are included in counts but excluded from money calculations. See [`Analytics_charts/findings.md`](Analytics_charts/findings.md) for the reported figures and caveats.

## Database design

[`01_schema.sql`](01_schema.sql) defines 19 tables, including:

- Users, roles, and role permissions: `APP_USERS`, `ROLES`, `ROLE_PERMISSIONS`.
- Claims and reference data: `CLAIMS`, `AIRPORTS`, `AIRLINES`, `CLAIM_TYPES`, `CLAIM_SITES`, `ITEM_CATEGORIES`, `CLAIM_STATUSES`.
- Workflow records: `CLAIM_NOTES`, `ALERTS`, `AUDIT_LOG`.
- Loading and analysis records: `LOAD_LOG`, `REJECTED_CLAIMS`, `MONTHLY_CLAIM_STATS`, `PREDICTIONS`, `PREDICTION_EVAL`, `AI_QUERY_LOG`.

Foreign keys, uniqueness constraints, and check constraints protect key relationships and values. `CLAIMS` stores both imported historical rows and application-submitted claims, distinguished by `SOURCE`.

## PL/SQL implementation

- [`03_security_rules.sql`](03_security_rules.sql): `PKG_RULES` centralizes thresholds; `PKG_SECURITY` checks the supplied user ID, account activity and role permissions and writes audit records through `log_action`.
- [`04_load_pkg.sql`](04_load_pkg.sql): `PKG_LOAD` handles parsing, cleaning, validation, loading, rejected rows, and load reports.
- [`05_claims_pkg.sql`](05_claims_pkg.sql): `PKG_CLAIMS` implements claim submission, assignment, decisions, settlement, notes, passenger claim viewing, and reopening. `PKG_ADMIN` includes application-user activation management.
- [`06_triggers.sql`](06_triggers.sql): triggers create hotspot and high-value alerts, flag claims requiring manager approval, maintain closure dates, block direct changes to closed claims, and audit claim and user changes.
- [`08_analysis.sql`](08_analysis.sql): `PKG_ANALYTICS` refreshes monthly statistics from claims.
- [`10_prediction.sql`](10_prediction.sql): `PKG_PREDICTION` produces moving-average and linear-regression forecasts and evaluates errors; `PR_FORECAST_ALERTS` creates forecast alerts.

The business-rule constants in `PKG_RULES` include a $50,000 claim maximum, a 730-day filing window, a $1,000 manager-approval threshold, a 50-open-claim officer workload threshold, and a 150% hotspot threshold. Refer to the package source for exact enforcement details.

## Analytics, predictions, and AI

[`09_analysis.py`](09_analysis.py) reads existing analysis views and writes new results to `output/`. The archived results are in `Analytics_charts/` and Flask serves its own PNG copies from `static/charts/`. The eight charts currently in the workspace are:

| Topic | Chart |
|---|---|
| Top airports | [`q1_top_airports.png`](Analytics_charts/q1_top_airports.png) |
| Claim outcomes | [`q2_outcomes.png`](Analytics_charts/q2_outcomes.png) |
| Top item categories | [`q2_top_items.png`](Analytics_charts/q2_top_items.png) |
| Yearly trend | [`q3_yearly_trend.png`](Analytics_charts/q3_yearly_trend.png) |
| Month of year | [`q3_month_of_year.png`](Analytics_charts/q3_month_of_year.png) |
| Weekday | [`q3_weekday.png`](Analytics_charts/q3_weekday.png) |
| Paid share by airline | [`q4_paid_by_airline.png`](Analytics_charts/q4_paid_by_airline.png) |
| Paid share by item | [`q4_paid_by_item.png`](Analytics_charts/q4_paid_by_item.png) |

[`11_ai_assistant.py`](11_ai_assistant.py) contains an AI assistant that uses selected database queries for verified facts and can request a plain-language explanation from a local Ollama service. For example, ask how many claims were recorded in 2015. The assistant separates the Oracle result from the explanation generated by local Ollama using `qwen2.5:0.5b`.

## Demonstration

For offline review, open [the findings](Analytics_charts/findings.md) and charts above. No database or server is needed.

The classroom scripts require the TSA source data and staging setup described in `02_staging.sql`. Review each script individually. The loader, monthly refresh and forecast calls are separate from package creation. The examples in `07_demo_rules.sql` intentionally raise errors, commit claims and change user state. Check the example dates, seeded IDs and airport data before a demonstration. The analysis script uses pandas, matplotlib and oracledb. It reads ORACLE_USER, ORACLE_PASSWORD and ORACLE_DSN. Its default service and the standalone AI program target XEPDB1. Do not use those defaults for the isolated website.

### Local website with an existing web database

Leave any running instance alone. Only launch on a free port 5000 from FinalProject using a separate shell with Flask, oracledb and requests installed. The web environment must already provide the matching web and claims packages, role permissions, populated forecasts and proxy logins on `127.0.0.1:1522/SLLPAS_TEST`. Database provisioning is outside this submission. Ollama uses port 11434 and `qwen2.5:0.5b`.

In a dedicated PowerShell session, use a private session database and a hidden password prompt. The HTTP cookie setting is for loopback use only.

```powershell
$env:ORACLE_DSN = '127.0.0.1:1522/SLLPAS_TEST'
$env:ORACLE_PROXY_USER = 'SLLPAS_FLASK'
$env:FLASK_SESSION_DB = Join-Path $PWD 'instance/local-demo.sqlite3'
$env:FLASK_COOKIE_SECURE = '0'
$env:FLASK_SECRET_KEY = python -c "import secrets; print(secrets.token_urlsafe(48))"
try {
    $env:ORACLE_PROXY_PASSWORD = [Net.NetworkCredential]::new('', (Read-Host 'Proxy password' -AsSecureString)).Password
    python -B .\12_web_app.py
} finally {
    Remove-Item Env:ORACLE_PROXY_PASSWORD, Env:FLASK_SECRET_KEY -ErrorAction SilentlyContinue
}
```

Open http://127.0.0.1:5000 only for an authorized live demonstration. Login uses Oracle and claim actions can change records. Stop your own session with Ctrl+C and close the dedicated shell.
Link for the demo video: https://docs.google.com/videos/d/1tHttuq1aoEtYjgbQDpVrvzyNW6Zl8jkhFm-2A6NM4GU/play?usp=sharing
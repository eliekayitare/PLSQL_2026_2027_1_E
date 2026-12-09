# AgriFin Big Data Project Journey and Reproduction Guide

This guide records how the AgriFin Big Data foundation was built, in the order
the work happened. It combines the decisions, commands, observed results,
failures, fixes, and the next checks needed to move safely into PL/SQL.

It is also a playbook for classmates. The **workflow** can be reused; the
AgriFin topic, schema, data, business rules, thresholds, and numeric results
must not be copied as if they applied to another project. Each student needs
their own approved topic and evidence from their own files and database.

> **Current status at a glance:** the WFP Rwanda ETL data, analysis, forecast
> prototype, interactive local chatbot, and role-based React web application
> have been run and checked. The chatbot has answered a live market-count
> question and rejected a worldwide general-knowledge question as out of scope.
> Before calling the AI requirement fully rubric-compliant, close the
> read-only-views gap described in
> [AI: what works and what still needs checking](#step-9-design-ai-data-access-and-protect-oracle-credentials).
> The PL/SQL packages and triggers compile as `VALID` in the development
> schema; authenticated harvest, loan, disbursement, repayment, and account
> workflows have also passed a live temporary-data integration check.

## 1. Start with the actual requirements

Before creating scripts, read the official
[Final Project Requirements](./Final%20Project%20Requiremets.pdf) and
the project's own approved proposal. The course requires an individual,
approved topic using real public data; do not copy another student's topic or
AgriFin's business rules.

The project specification is worth 40 marks. Its rubric breaks down as follows:

| Component | Marks | Evidence expected |
|---|---:|---|
| Proposal | 2 | Real problem, roles, rules, questions, and real data |
| Database design | 5 | Tables, keys, constraints, and normalization |
| Business rules, roles, and access | 12 | PL/SQL procedures, functions, cursors, packages, triggers, and exceptions |
| Real data loaded and cleaned | 5 | Oracle ETL using `BULK COLLECT`/`FORALL` |
| Answers, charts, findings, and prediction | 4 | Data-driven findings and model comparison |
| Ask Your System (AI) | 3 | Natural-language interface over read-only views |
| Easy interface | 3 | Website or PL/SQL menu system |
| Final demo | 6 | Working demonstration and explanation |

Important shared technical requirements include:

- At least 10 related tables designed for both transaction processing and
  analytics, with primary keys, foreign keys, and constraints.
- More than 10,000 rows of real public data.
- Preserve raw/source data in staging, clean and validate it, and record
  rejected rows with reasons.
- The actual Oracle load must use PL/SQL `BULK COLLECT`/`FORALL`; Python may
  profile and transform the source but must not replace the required PL/SQL
  business logic.
- Enforce business rules and role checks in PL/SQL, not only in a website or
  Python layer. The requirements also call for at least four meaningful
  triggers and an immutable, queryable audit trail.
- The AI feature is specified as using **read-only views, with no direct table
  access**. See the important status note in Step 10 below.
- Keep credentials in environment variables, submit the required SQL,
  notebooks, README, short report, and progressive Git history, and be ready
  to explain and modify the work during the demo.

Turn each requirement into something verifiable: a test, a query, a database
object, a notebook output, or a demo step. A file existing in the repository
does not prove the database object was deployed or the feature works.

## 2. Project goal and scope

AgriFin is an Oracle-backed micro-credit and harvest-valuation platform for
Rwandan smallholders. Its Big Data work connects public WFP food-price and
market-registry data to the planned farmer, harvest, loan, and repayment
functions. The aim is to make price analysis, forecasts, and later credit
decisions evidence-based.

For this project, the public sources are:

- `Data_Set/wfp_food_prices_rwa.csv` — WFP Rwanda price observations.
- `Data_Set/wfp_markets_rwa.csv` — the broader market registry.

The work is grouped by purpose:

- [Big Data folder guide](./Agrifin/Final/Big_data/README.md)
- [ETL modules](./Agrifin/Final/Big_data/etl/)
- [EDA and ML notebook, report, and code](./Agrifin/Final/Big_data/eda_ml/)
- [AI assistant CLI and notebook](./Agrifin/Final/Big_data/ai_assistant/)
- [Focused tests](./Agrifin/Final/Big_data/Tests/)
- [PL/SQL folder guide](./Agrifin/Final/PLSQL/README.md)

## 3. Chronological build log

Each phase below explains why we did it, what we changed, how we checked it,
and what another project should verify before moving on.

### Step 0 — Get topic and requirements approval first

**Why:** The rubric requires an individual, approved topic. Starting with code
before confirming the problem, users, business rules, questions, and available
real data risks building the wrong thing.

**AgriFin decision:** Link verified harvest information and WFP market prices
to micro-credit decisions, with analytics and a natural-language analyst.
Farmers, market officers, administrators, and an AI analyst have different
responsibilities.

**Repeat this for your topic:**

1. Write a short problem statement grounded in a real need.
2. Name the user roles and what each may do.
3. List the proposed business rules and the questions the system should answer.
4. Identify a public source, its license, row count, date coverage, fields, and
   update frequency.
5. Submit the proposal and obtain instructor approval before implementation.
6. Save the exact approved proposal and rubric with the project materials so
   the AI helper can use them as the source of truth.

**Gate:** Do not proceed until the topic is approved and the source data has
been obtained.

### Step 1 — Find and inspect the real data

**First problem encountered:** Running the inspection script initially
reported that `wfp_food_prices_rwa.csv` could not be found. The script depended
on the working directory rather than the repository's actual `Data_Set`
location.

**Fix:** Resolve the data paths from the script's location, not the shell's
current directory. The inspection script now reads the project dataset and
market file from the repository.

**Inspect before designing tables:**

```powershell
Set-Location C:\path\to\your\repository
python path\to\inspect_your_data.py
```

For this Windows setup, the inspected script was run as:

```powershell
C:\Python314\python.exe Agrifin\Final\Big_data\eda_ml\inspect_wfp_data.py
```

The first inspection exposed an additional issue: the source CSV header names
did not match the names assumed by the first script. We aligned the
interpretation to the actual header and ensured the header row was not counted
as data.

**Observed AgriFin facts (not universal expectations):**

- `wfp_food_prices_rwa.csv` contains 157,793 price observations.
- The inspected price data spans 2000-01-15 through 2026-08-15.
- The market registry contains 320 Rwanda markets, while price observations
  reference only 109 of them.
- The raw price file had UTF-8 encoding and no missing values in the required
  date and price fields in the EDA checks. Optional fields such as USD values
  and coordinates need separate missingness checks.
- Commodity IDs and source units must be interpreted from the file rather
  than guessed from a proposal or a sample.

**Important lesson:** The proposal initially described different date coverage
and an earlier outlier idea. The inspected files and database queries are the
evidence for the implementation; reconcile proposal wording with actual
source facts before the final report.

**Gate:** Record column names, data types, row count, nulls, duplicates,
uniqueness, valid ranges, date range, units, and source provenance. Do not
silently drop data to make a load succeed.

### Step 2 — Design the Oracle schema around the problem

The first schema had only a few dimension tables and was not sufficient for
the planned work. We expanded it before writing the loader. The core design
separates geography, markets, categories, commodities, price facts, and the
farmer/credit entities. Primary and foreign keys, uniqueness rules, numeric
checks, and valid status/type constraints protect the data.

The schema is in [00-schema.sql](./Agrifin/Final/PLSQL/schema/00-schema.sql). It was later extended
with farmer pseudonyms and harvest seasons to support the AI/privacy and
harvest-context design. Separate staging scripts define raw WFP prices and raw
markets:

- [Raw price staging](./Agrifin/Final/PLSQL/etl/01-wfp-raw-staging.sql)
- [Raw market staging](./Agrifin/Final/PLSQL/etl/02-wfp-markets-staging.sql)
- [Prediction table](./Agrifin/Final/PLSQL/analytics/03-maize-predictions.sql)
- [Farmer and season support](./Agrifin/Final/PLSQL/ai_assistant/05-ai-farmer-context.sql)

**Design principle:** Keep raw snapshots distinct from normalized
production/analytical tables. Do not overload the raw tables as the application
model, and do not erase source values during normalization.

**Gate:** Check that every table serves a known requirement, every relationship
has a key, and the schema meets the course minimum. Run the DDL in a controlled
development schema and verify the resulting objects before ETL.

### Step 3 — Configure Python and Oracle without exposing credentials

The work uses Python, Pandas, `oracledb` Thin mode, and Oracle XEPDB1. The
connection helper reads local environment variables through `python-dotenv`.
The `.env` file is Git-ignored; it must never be copied into a report, notebook
output, screenshot, or chat message.

Install the project's declared dependencies from the repository root or
Big Data folder:

```powershell
C:\Python314\python.exe -m pip install -r Agrifin\Final\Big_data\requirements.txt
```

Set the Oracle ETL connection variables locally (names only; values are
private):

```ini
ORACLE_USER=<your-development-schema-user>
ORACLE_PASSWORD=<set-locally>
ORACLE_DSN=<your-host-port-service>
```

Then verify the connection using [config.py](./Agrifin/Final/Big_data/etl/config.py):

```powershell
C:\Python314\python.exe Agrifin\Final\Big_data\etl\config.py
```

The check should report a successful Oracle connection and driver mode without
printing the password. Never use an instructor or broadly privileged account
as a shortcut for the chatbot.

**Troubleshooting learned:** `load_dotenv(..., override=False)` means an
already-set Windows process environment variable overrides the `.env` entry.
If the file appears correct but a connection still uses stale settings, check
whether the relevant environment variables are already set in that terminal.
Do not print their values when diagnosing.

**Gate:** Confirm the expected Oracle service/container and session user using
a safe query, then close the connection. Do not start a write operation as a
connection test.

### Step 4 — Transform and validate while preserving the source

The transformation function produces normalized DataFrames and source
snapshots; it does not write to Oracle. It validates required columns,
dates, numeric values, coordinates, currencies, price types, market
references, IDs, and cross-file consistency. It retains source row IDs and
file hashes so a loaded or rejected record can be traced to its source.

The full market registry was added after comparing it with the price data.
This matters because 320 registered markets are not the same as the 109
markets with observed price rows.

The AgriFin screening rule is **non-destructive**:

- Observations above 1,685 RWF are logged for screening; the original price
  observation remains in `food_prices`.
- Count-based `Unit` commodities are marked non-comparable and are excluded
  from that price threshold comparison.
- The threshold is specific to this project and must not be copied into
  another project's cleaning logic without evidence and approval.

Run the transformer and its focused tests:

```powershell
C:\Python314\python.exe Agrifin\Final\Big_data\etl\transform.py
C:\Python314\python.exe -m unittest discover -s Agrifin\Final\Big_data\Tests -p "test_transform.py" -v
```

**Observed transformation output:** 5 provinces, 31 districts, 320 markets,
8 commodity categories, 65 commodities, 157,793 prices, and 14,502 screening
flags. Values are from this dataset and can change if the source changes.

**Gate:** Confirm output counts, required types, primary/foreign-key mappings,
and that screening flags do not remove source records. Resolve every
transformation exception before loading.

### Step 5 — Load raw and clean data with the required Oracle bulk technique

The loader uses Oracle operations for dimension merges and loads prices in
batches through PL/SQL `BULK COLLECT`/`FORALL SAVE EXCEPTIONS`. Rejected price
rows are recorded with source row IDs and an error reason. The batch size is
1,000 by default. Raw price and market snapshots are stored alongside the
normalized facts.

This step exposed database-driver and PL/SQL errors that were fixed before
the successful load:

1. **DPY-3013 on a CLOB bind:** Changed to declare the payload as
   `oracledb.DB_TYPE_CLOB` using `cursor.setinputsizes(...)` and pass the JSON
   string directly.
2. **Large JSON test returned ORA-01460:** Tested the actual PL/SQL
   `JSON_TABLE`/bulk-collect path rather than treating a standalone SQL
   expression as proof that the loader path failed.
3. **ORA-00911 at `%` in `SQL%BULK_EXCEPTIONS`:** Moved the bulk error code and
   `SQLERRM` into PL/SQL local variables before inserting the rejection log.
4. A read-only or empty-batch check was used to compile and exercise the block
   before loading the full dataset.

**Do not use a full production load as a test.** Inspect the current database
counts first. A failed transactional load can roll back, but DDL and some
client operations commit independently; do not blindly rerun a script when
you do not know which statements already succeeded.

After an approved load, the observed Oracle counts were 157,793 raw prices,
157,793 clean prices, 320 raw markets, 320 normalized markets, and 14,502
screening log entries. These reconciliations proved the raw and cleaned price
counts agreed and that the full registry was present.

**Gate:** Compare source, transformed, and Oracle counts; check duplicates,
foreign-key orphans, rejected-row explanations, and rollback behavior. Record
the evidence before moving on.

### Step 6 — Orchestrate repeatable and incremental runs

[pipeline.py](./Agrifin/Final/Big_data/etl/pipeline.py) ties together the transform and load steps,
structured logging, database totals, and an incremental date watermark.
By default it compares the latest `food_prices.price_date` with the source and
loads newer observations. `--full` is intended only for an empty
`food_prices` table and the loader protects against duplicating an existing
full load.

```powershell
# Default incremental mode; this writes to Oracle.
C:\Python314\python.exe -m Agrifin.Final.Big_data.etl.pipeline

# Full initial load only when the target is empty and the run is approved.
C:\Python314\python.exe -m Agrifin.Final.Big_data.etl.pipeline --full
```

**Known limitation:** A date watermark does not detect a corrected or newly
added source row whose date is at or before the latest loaded date. For a
changed historical source, use an explicit reconciliation/upsert strategy;
do not assume "incremental" means every type of source correction is captured.

**Gate:** Run unit tests first, query current counts, review logs, then run the
pipeline only when a database write is intended.

### Step 7 — Query Oracle read-only for EDA

The EDA notebook, [eda_and_ml.ipynb](./Agrifin/Final/Big_data/eda_ml/eda_and_ml.ipynb), reads the loaded
Oracle data with `SELECT` queries and produces analysis and charts. It does
not perform DML. The analysis checks required and optional missingness,
market coverage, screening records, geography, and historical maize prices.

Observed findings included:

1. All 157,793 raw price rows had corresponding clean price rows, with required
   `price_date` and `price_rwf` values present in the checks.
2. The database held 320 registered markets, with price observations in 109.
3. There were 14,502 screening flags, approximately 9.19% of the price rows;
   the flags were logged without removing the price observations.
4. Commodity ID 51 (maize) had 6,661 observations and enough monthly history
   for forecasting.

The notebook includes price-trend, regional-coverage, and screening/outlier
visualizations. Findings and charts are evidence for the report, not
substitutes for the SQL queries that produced them.

**Gate:** Confirm notebook queries are read-only, save the executed notebook
and chart outputs, and explain what each chart does and does not establish.

### Step 8 — Compare forecasting models and store predictions

The prediction work compares a last-value baseline, Linear Regression, and
Random Forest using a chronological holdout. The time-series ordering avoids
randomly mixing future observations into training. The selected model is then
used to forecast January–March 2027, and the results and evaluation metrics
are stored in `MAIZE_PRICE_PREDICTIONS` with a `MERGE`.

For this AgriFin run, Linear Regression had the lowest holdout errors:

- MAE: 143.02 RWF
- RMSE: 166.65 RWF
- MAPE: 26.06%

Its Q1 2027 forecast values were approximately 528.41 RWF/kg in January,
507.35 RWF/kg in February, and 488.19 RWF/kg in March. Nine model/month rows
were stored across the three compared models.

These are **model outputs, not observed prices** or guaranteed future values.
Do not reuse the model winner, metrics, or predictions for a different
dataset. Explain the time split, baseline, feature choices, error metrics, and
limits in the report.

**Gate:** Reproduce metrics from a saved run, verify the prediction table
separately, and confirm the original price row count did not change.

### Step 9 — Design AI data access and protect Oracle credentials

The early design explored curated views such as `V_AI_FOOD_PRICES`,
`V_AI_MARKETS`, `V_AI_MAIZE_PREDICTIONS`, and a pseudonymous farmer summary.
The SQL definitions are in
[04-ai-read-only-views.sql](./Agrifin/Final/PLSQL/ai_assistant/04-ai-read-only-views.sql). The farmer
context migration is in
[05-ai-farmer-context.sql](./Agrifin/Final/PLSQL/ai_assistant/05-ai-farmer-context.sql), and the
administrator role/grant script is in
[07-ai-security.sql](./Agrifin/Final/PLSQL/ai_assistant/07-ai-security.sql).

The views were designed to aggregate one-to-many financial data independently
before joining, so joining harvests, loans, and repayments does not inflate
totals. The farmer view uses a random pseudonym token rather than exposing a
sequential farmer ID. Harvest seasons need real configured date boundaries;
do not invent season codes or claim a final eligibility decision when policy
enforcement has not been implemented.

For the dynamic local chatbot, a dedicated Oracle account and role were
created. We verified that the `AI_ANALYST` account was open, had
`CREATE SESSION`, and held `AGRIFIN_AI_READONLY`. The role had 17 `SELECT`
grants on `LECTURER` application tables. The actual password is local-only and
must never be included in this guide.

#### Important rubric gap to close

The written specification says the AI should use **read-only views and have no
direct table access**. The chatbot that was successfully tested dynamically
generated and validated a query against `LECTURER.MARKETS`, which is a base
table. That proves the chatbot works; it does **not** prove compliance with
view-only access. The view SQL file existing is not proof the views were
deployed or that the chatbot uses them.

Before claiming full AI rubric compliance:

1. Verify which `V_AI_*` views actually exist in Oracle.
2. Deploy and test only the approved views, if not already present.
3. Give the chatbot account `SELECT` on those views only; remove direct
   base-table grants from its effective roles.
4. Make the chatbot's metadata discovery and SQL validator allow only those
   views, not every granted schema table.
5. Re-run read-only tests and confirm that a direct base-table query is denied
   by Oracle as well as by the application.

This is especially important if the AI can return named farmer history:
database read-only is not the same as privacy-limited. Keep the model local
and expose only the data the approved design actually requires.

### Step 10 — Build, launch, and test the flexible chatbot

The user explicitly wanted users to type their own questions, not choose from
prewritten prompts. The implemented prototype therefore asks a local LLM to
translate natural language into a query plan from live schema metadata. It
does not fine-tune or train the language model. The forecasting model from
Step 8 is a separate ML task.

The current Python chatbot:

- Uses local Ollama (`llama3.2:3b` was installed for the AgriFin test).
- Connects with the dedicated AI Oracle credentials, not the broad
  `LECTURER` owner credentials.
- Parses generated SQL with SQLGlot; permits one `SELECT` over allowlisted
  application objects; rejects DML, DDL, package calls, system schemas, and
  multiple statements; and executes inside an Oracle read-only transaction.
- Bounds returned context to 100 rows and asks the local model for a
  plain-language summary.
- Shows the user only the answer, not the generated SQL or raw result table.
- Classifies out-of-scope questions and returns a short scope message.

Local chatbot settings belong in the ignored
`Agrifin/Final/Big_data/.env` file. Use placeholders like these only as a
template; set real values on your own machine:

```ini
AI_ORACLE_USER=AI_ANALYST
AI_ORACLE_PASSWORD=<set-locally>
AI_ORACLE_DSN=<your-host-port-service>
AI_ORACLE_SCHEMA=<your-application-schema>
OLLAMA_MODEL=<installed-model-tag>
OLLAMA_BASE_URL=http://127.0.0.1:11434
```

Do not commit `.env`, paste it into chat, or use `LECTURER` as the chatbot
account. The local model endpoint must stay on loopback for this private-data
design.

Run the focused tests and start an interactive chat separately:

```powershell
C:\Python314\python.exe -m unittest discover -s Agrifin\Final\Big_data\Tests -p "test_ai_chatbot.py" -v
C:\Python314\python.exe Agrifin\Final\Big_data\ai_assistant\ai_chatbot.py
```

Check Ollama independently:

```powershell
ollama list
Invoke-RestMethod http://127.0.0.1:11434/api/tags
```

If the model listed in `.env` is not installed, pull that model locally with
`ollama pull <model-tag>`. An installed model is not necessarily a running
Ollama server; the local API must respond.

#### Chatbot errors we encountered and how we diagnosed them

| Symptom | What it meant | Resolution/check |
|---|---|---|
| `Missing required setting AI_ORACLE_SCHEMA` | The chatbot had not loaded all required environment values | Add the required local `.env` keys and check process environment overrides |
| `ORA-01017` | Oracle rejected the configured login | Check account status, grants, user name, DSN/service, and privately reset the account password if needed |
| `WinError 10061` to `127.0.0.1:11434` | No Ollama API was listening at the configured local endpoint | Install/start Ollama, check `ollama list`, and call `/api/tags` |
| Python `TimeoutError` | Local inference was slower than the original 90-second limit | The timeout was raised to 300 seconds; a cold simple prompt took about 59 seconds |
| Model returned SQL plus an out-of-scope or clarification flag | Small local models can produce inconsistent structured output | Treat out-of-scope/clarification as a no-query result, discard accompanying SQL, and safely reject invalid SQL |

The first successful live question, “How many markets do we have?”, returned
320. The question “How many countries are there in the world?” returned an
out-of-scope message rather than misrepresenting the one country code in a
Rwanda dataset as a worldwide total. The current CLI and notebook display only
the answer.

**Current validation evidence:** 20 focused chatbot tests passed, notebook
JSON parsed successfully, and the live market-count and out-of-scope checks
completed. Model classification is still probabilistic; maintain real
in-scope/out-of-scope test questions and rely on Oracle grants plus SQL
validation for the security boundary.

### Step 11 — Add synthetic data before testing PL/SQL workflows

The WFP price and market tables already contain the real dataset, but the
farmer, harvest, loan, and repayment tables are empty. PL/SQL procedures and
triggers are much harder to test meaningfully against empty transactional
tables. A separate seed script was therefore added:
[06-demo-data.sql](./Agrifin/Final/PLSQL/demo_data/06-demo-data.sql).

It ensures every one of the 17 AgriFin schema tables has at least five rows.
Preloaded market, price, screening, staging, and forecast tables that already
hold five or more records are left unchanged. This protects the 157,793 real
WFP price rows, 320 real markets, existing price-screening history, and
forecast rows. The transactional tables receive five linked, conspicuously
synthetic `DEMO` farmers, pseudonyms, seasons, harvests, loans, repayments,
and audit examples; on the inspected database these tables were empty. If the
script is used against a fresh empty schema, it also seeds the minimum
supporting dimension, staging, price, and prediction rows needed to reach
five in each table. It uses stable identifiers/markers so a second run does
not duplicate demo records. The DML is in one PL/SQL block: it commits on
success and rolls back on error. Run it in a development schema only, as a
standalone script with no unrelated uncommitted transaction.

The connected Oracle schema also contains pre-existing university sample
tables (`STUDENTS`, `COURSES`, `ENROLLMENTS`, and related tables). Those are
not part of AgriFin and this script deliberately does not seed or modify them.
“Five per table” here means the 17 AgriFin project tables, not every unrelated
table owned by the database user.

Run the seed script using **Run Script / F5**, not Run Query:

```text
Agrifin/Final/PLSQL/demo_data/06-demo-data.sql
```

The final verification query reports both total rows and tagged demo rows per
AgriFin table. Every total should be at least 5. On the current database, only
the empty transactional/support tables should gain demo rows; the already
populated WFP and prediction tables should remain unchanged. This script has
been statically checked against the current schema, but it has not been run
against the live database; verify the query output before using the data for
PL/SQL tests. Keep demo records clearly identified in reports and exclude
them from real-data findings and production forecasts.

### Step 12 — Reduce and diagnose local AI response time

The chatbot makes two sequential local model requests for an in-scope data
question: first Ollama plans the SQL from the schema, then it summarizes the
database results. Before the latest latency tuning, a warm test measured 12.2
seconds for planning, 5.2 seconds for summarization, and 19.2 seconds overall,
including Oracle schema lookup and query work. The model was also slower on
earlier cold starts. This explains why a cold first response can feel slow:
local model loading and two LLM inferences are in the critical path. A large
schema prompt and CPU/RAM availability can add more latency.

The chatbot now asks Ollama to keep the model loaded for 30 minutes, sets
deterministic temperature, caps generated output (384 tokens for query
planning and 128 for the summary), retains a 300-second timeout, and prints
“Thinking locally...” immediately so the terminal does not appear idle.
`ai_chatbot.py` unit tests verify the request options. After these changes,
two complete warm answer calls took 12.0 and 12.8 seconds. A slow cold first
turn can still happen; if repeat warm turns are also taking minutes, measure
the planner and summary calls separately and check local CPU/RAM usage, the
model tag, and Ollama server health before changing model size or query logic.

### Step 13 — Build the authenticated role-based web application

The live-schema checks supplied for this phase confirmed `HARVESTS.SEASON_CODE`
and `FARMER_PSEUDONYMS` exist, with five farmer rows. The core schema script
also defines these objects, so do not run the older
[05-ai-farmer-context.sql](./Agrifin/Final/PLSQL/ai_assistant/05-ai-farmer-context.sql)
unless a later schema check proves the live database is missing them.

The web interface is a React/TypeScript single-page application backed by a
Django 5.2 JSON API. It supports three database-backed roles: `FARMER`,
`MARKET_OFFICER`, and `SYSTEM_ADMIN`. Because the API uses a shared Oracle
connection pool, Oracle's `SESSION_ROLES` cannot distinguish the end users. The
[app authentication tables](./Agrifin/Final/PLSQL/schema/01-app-auth-tables.sql)
and [authorization package](./Agrifin/Final/PLSQL/business_rules/09-auth-pkg.sql)
instead map expiring, revocable session-token hashes to app users and roles;
the browser receives only a signed, HttpOnly cookie and never connects to
Oracle.
The [exceptions package](./Agrifin/Final/PLSQL/business_rules/08-exceptions-pkg.sql)
centralizes business error codes.

The portal source and setup guide are in
[Agrifin/Final/webapp](./Agrifin/Final/webapp/README.md). It uses the auth and
business-rule packages for sign-in, farmer harvest and loan submissions, and
the governed staff workflows. Farmers see their own harvests, loans, and
repayments; Market Officers verify harvests and approve or reject pending
loans; System Admins disburse approved loans and manage app accounts. Staff can
record repayment receipts against disbursed loans. Oracle-backed market
analytics, saved forecasts, scoped CSV reports, and the local Ollama assistant
are available in the role-aware UI. The assistant uses its separately
configured read-only Oracle account; farmer context and reports are scoped to
the signed-in farmer. Harvest benchmarks are selected server-side from the
latest comparable per-kilogram retail price in the farmer's district.

Financial records do not expose arbitrary edit/delete operations: state
changes go through role-checked PL/SQL packages and guarded triggers. The
current repayment schema has no schedule, fee, or interest-allocation policy,
so the UI records dated payments without inventing an outstanding balance.

On 2026-12-09, the latest workflow packages and guard triggers compiled with no
related `USER_ERRORS`; all checked auth, business, workflow, and admin objects
were `VALID`. A live temporary-data test verified harvest creation and review,
the two-season BR3 cap, loan approval, farmer role denial, admin disbursement,
repayment receipt entry, admin account creation, farmer pseudonym creation,
and last-admin protection. The test cleaned up its temporary accounts and
business rows. The live schema has one active account for each app role. The
Django suite passes 37 tests, and the frontend passes strict lint and a
production TypeScript/Vite build.

## 4. What is complete, what is not, and what comes next

### Demonstrated for this project

- Source inspection and path handling.
- A normalized Oracle schema plus raw WFP staging structures.
- Data transformation with source tracing and non-destructive screening.
- PL/SQL bulk-loading path and an orchestrated incremental ETL.
- Raw and cleaned price data, the full market registry, and screening records
  reconciled in Oracle.
- Read-only EDA and saved charts/findings.
- Baseline/Linear Regression/Random Forest comparison and persisted maize
  forecast rows.
- A locally running interactive chatbot with a dedicated AI account and
  answer-only UI.
- A React/TypeScript web application with a Django JSON API, role-based
  dashboards, package-backed business workflows, scoped analytics/reports,
  assistant integration, and an admin audit/trigger monitor.
- A live temporary-data Oracle integration check covering staff review,
  disbursement, repayment, account provisioning, and authorization boundaries.

### Still required before the full project is finished

1. **Close view-only AI access** as described in Step 9; the tested dynamic
   chatbot currently queried a base table.
2. **Complete the broader PL/SQL regression testing.** Scripts are in
   `Agrifin/Final/PLSQL/business_rules/10-business-rules-pkg.sql` and
   `11-business-rule-triggers.sql`. They implement the documented BR1–BR4
   behavior, farmer-facing package operations, harvest-price and loan checks,
   autonomous auditing, and protection from audit-row updates/deletes.
   The current BR4 implementation enforces the 15% cap; risk-tier pricing is
   not implemented because the live loan schema has no risk-tier field or
   approved tier mapping. The live workflow smoke test passed, but still run
   the dedicated boundary and audit-immutability scripts.
3. Run
   `Agrifin/Final/PLSQL/business_rules/13-authenticated-integration-tests.sql`
   to test actual harvest and loan DML, including two-season eligibility,
   inactive-farmer rejection, loan-cap boundaries, interest-rate rejection,
   and audit immutability. Demo fixtures should be loaded before the
   business-rule triggers because some are intentionally ineligible for a new
   loan. The integration script itself commits temporary setup and cleanup;
   immutable autonomous audit entries remain as test evidence.
4. Verify audit INSERT/UPDATE/DELETE entries, audit-row immutability, and each
   user role with positive and negative cases. The app service account should
   use package operations and have no direct DML grants on guarded tables.
5. Use the developer-only PL/SQL rule menu in
   `Agrifin/Final/PLSQL/demo_menu/run_menu.sql` for interactive BR1-BR4
   demonstrations, then show the corresponding role-based browser workflows.
   The live schema currently has an active account for each app role; keep
   their credentials private and verify them before the demo. Prepare a
   walkthrough explaining schema, data lineage, ETL, findings, model
   comparison, AI safeguards, audit evidence, and PL/SQL enforcement.
6. Finish the README and short report with screenshots and actual, reproducible
   results. Push work progressively to the student's own required branch.

## 5. Reusable gates for a classmate's different project

Use the gates in order. A downstream phase should not be called complete just
because a script ran once.

1. **Proposal gate:** approved topic, real public source, users, rules, and
   questions are clear.
2. **Data gate:** actual headers, types, size, keys, nulls, ranges, units,
   duplicates, date range, and provenance documented.
3. **Design gate:** enough related transactional and analytical tables,
   constraints, raw staging, audit/rejection plan, and a diagram.
4. **Connection gate:** environment-only credentials, correct service/user,
   no secrets in Git or logs.
5. **Transform gate:** deterministic cleaning rules, traceable source rows,
   tests for edge cases, no unapproved destructive filtering.
6. **Load gate:** PL/SQL bulk path tested on small/empty batches first;
   transactions and reject logging verified; source/Oracle totals reconciled.
7. **Analysis gate:** read-only EDA, at least three explainable findings,
   charts tied to queries, and a saved notebook.
8. **Prediction gate:** baseline and at least two model comparisons using a
   time-appropriate split, documented metrics, limitations, and persisted
   predictions if required.
9. **AI gate:** only approved read-only views, no direct base-table grants,
   restricted SQL/query surface, result bounds, privacy choices documented,
   out-of-scope and adversarial prompts tested.
10. **PL/SQL gate:** every approved business rule enforced and tested in
    procedures/functions/packages/triggers with useful exceptions and audit.
11. **Demo gate:** demonstrate a normal case, an invalid/unauthorized case, a
    report/chart, a prediction, and a safe AI query; explain the implementation
    without relying on the assistant to answer technical questions.

For each gate, ask the AI helper to report **evidence, uncertainty, blockers,
and the next smallest action**. Require it to distinguish facts from
assumptions.

## 6. Starter prompt for an AI project helper

Classmates can adapt this prompt after sharing their own approved proposal,
official rubric, source-data path/header, current scripts, and sanitized error
messages:

> I am completing an individual database, PL/SQL, and Big Data final project.
> First read my official project requirements and approved proposal. My topic
> and data are my own; do not copy another student's schema, thresholds,
> metrics, or business rules. Start by inventorying my current files, database
> state, dataset shape, and completed evidence. Do not claim a database object
> or load succeeded unless I provide a query result or you can verify it.
>
> Guide me through one phase at a time: data inspection; relational schema;
> secure environment configuration; transformation and tests; raw staging and
> PL/SQL `BULK COLLECT`/`FORALL` loading; count reconciliation; read-only EDA
> with findings/charts; chronological model comparison and prediction; a
> view-only read-only AI interface; then PL/SQL business-rule packages,
> procedures, functions, exceptions, roles, triggers, audit, and demo.
>
> Before any database write, explain what it changes and ask for approval.
> Never print, request, or commit credentials. Do not put business rules in
> Python or a web client. Test the smallest relevant behavior, preserve raw
> inputs, log rejected rows, and report exact commands/results and remaining
> limitations. If the requirements conflict with my design, show the conflict
> before implementation.

## 7. Final practical advice

- Work from the approved proposal and rubric, not a copied implementation.
- Keep a dated evidence log in your report or Git history: command, query,
  result, and what it proves.
- Run tests before writing to Oracle; verify counts after writes.
- Use a dedicated least-privilege account for AI, and satisfy the rubric's
  view-only boundary rather than relying solely on prompt instructions.
- Do not describe a forecast as a fact, a screen as a final eligibility
  decision, or a local model as something your project trained.
- Keep project-specific assumptions—data thresholds, seasonal boundaries,
  loan rules, and market geography—explicit and instructor-approved.

# AgriFin Project Journey: Case Study and Classmate Playbook

This guide records how the AgriFin project was built, in the order the work
happened. Its commands, paths, data, schema, results, and decisions document
**AgriFin only**; they are not a starter implementation for another student.

Classmates may reuse the **process** in Sections 5–7 after replacing every
project-specific decision with evidence from their own approved proposal,
requirements, source data, and repository. Do not execute AgriFin commands or
copy its implementation into another student's project.

> **Current status at a glance:** local ETL, chatbot, Django portal, and frontend
> checks have passed. The workflow, credit-risk, and harvest-price-deviation
> migrations are applied in the configured LECTURER development schema, and
> the current AgriFin packages, triggers, and expected views compile as valid.
> Dashboard and farmer-record API smoke tests passed for all three synthetic
> profiles. The authenticated PL/SQL regression script and revised AI grants
> still need separate verification.

> **For classmates using an AI coding agent:** First open the classmate playbook
> in Sections 5–7 and use the starter prompt in Section 6 inside **your own
> project repository**. Do not ask the agent to continue this AgriFin
> implementation. It must identify your project's actual name and requirements
> before proposing work; if it cannot find your proposal or rubric, it must ask
> you for them rather than filling gaps with AgriFin details.

## 1. Start with the actual requirements

Before creating scripts, read the official
[Final Project Requirements](./Final%20Project%20Requiremets.pdf) and
the project's own approved proposal. The course requires an individual,
approved topic using real public data; do not copy another student's topic or
AgriFin's business rules.

The official project specification used for AgriFin is worth 40 marks. Its
rubric breaks down as follows. Classmates must compare this table with their
own current assignment; their official requirements take precedence if they
differ:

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
  access**. See the important status note in Step 9 below.
- Keep credentials in environment variables, submit the required SQL,
  notebooks, README, short report, and progressive Git history, and be ready
  to explain and modify the work during the demo.

Turn each requirement into something verifiable: a test, a query, a database
object, a notebook output, or a demo step. A file existing in the repository
does not prove the database object was deployed or the feature works.

## 2. Project goal and scope

**This section and the chronological build log in Section 3 are an AgriFin case
study, not instructions to reproduce AgriFin.** Classmates should read them for
process lessons only. Do not reuse the AgriFin business domain, database
objects, code, dataset, thresholds, model results, synthetic records, UI
screens, or credentials.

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

Earlier live verification found `AI_ANALYST` open with `CREATE SESSION` and
`AGRIFIN_AI_READONLY`, but that role then had 17 `SELECT` grants on
`LECTURER` application tables. The previous chatbot also queried a base table.
Those are historical results, not evidence that the revised source configuration
has been deployed.

The current source allowlists only eight curated `V_AI_*` views in metadata
discovery and SQL validation. The updated DBA script removes object grants on
the project schema from both `AGRIFIN_AI_READONLY` and `AI_ANALYST`, then grants
`SELECT` on the curated views only. A new
`V_AI_DISTRICT_LOAN_PORTFOLIO` view exposes district-level aggregates without
farmer identifiers. The source change is covered by unit tests, but database
grants and the new views still require deployment and live verification.

#### Deployment validation still required

Before claiming full AI rubric compliance:

1. Apply `04-ai-read-only-views.sql` after the credit-risk migration and
   `07-ai-security.sql` as a DBA in a development schema first.
2. Verify the AI account has only `CREATE SESSION` and the read-only role, and
   that the role has `SELECT` only on the approved views.
3. Confirm Oracle denies direct queries against base tables as well as the
   application validator rejecting those queries.
4. Re-run the local chatbot with the dedicated account and test aggregate,
   out-of-scope, and privacy-sensitive questions.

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
current source now includes flat-interest installment schedules, repayment
allocation, and rules-based credit scoring. These current schema objects have
been applied and compiled in the configured LECTURER development schema.

The earlier workflow baseline was checked in Oracle on 2026-12-09: its packages
compiled without related `USER_ERRORS`, and a live temporary-data test covered
harvest creation/review, the two-season BR3 cap, loan approval, role denial,
disbursement, repayment receipt entry, account creation, pseudonym creation,
and last-admin protection. On 2026-12-10, the additive workflow and credit-risk
migrations were applied; 276 schedule installments and 299 repayment
allocations were backfilled, and the current AgriFin packages/triggers/views
were valid. Farmer dashboard, harvest/sales, and loan APIs returned the
expected data for the three synthetic demonstration profiles. The standalone
authenticated PL/SQL regression script remains unrun. Two receipts on an older
synthetic demo loan exceed its scheduled total and remain unallocated; they
were not modified in this work.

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
  answer-only UI; current view-only grants still need Oracle verification.
- A React/TypeScript web application with a Django JSON API, role-based
  dashboards, package-backed business workflows, scoped analytics/reports,
  assistant integration, and an admin audit/trigger monitor.
- A live temporary-data Oracle integration check covering staff review,
  disbursement, repayment, account provisioning, and authorization boundaries.
- Current credit-risk, workflow, and price-deviation migrations deployed and
  compiled in the configured development schema; dashboard and farmer-record
  API smoke checks passed for all three synthetic profiles.

### Still required before the full project is finished

1. **Deploy and verify the view-only AI access** as described in Step 9. The
   source allowlist and grant script have been tightened, but those changes
   have not been applied to or tested against Oracle.
2. **Complete the broader PL/SQL regression testing.** Scripts are in
   `Agrifin/Final/PLSQL/business_rules/10-business-rules-pkg.sql` and
   `11-business-rule-triggers.sql`. They implement the documented BR1–BR4
   behavior, farmer-facing package operations, harvest-price and loan checks,
   autonomous auditing, and protection from audit-row updates/deletes.
   Credit profiles now derive a transparent score and capped interest rate
   from installment outcomes; this is a rules-based prototype, not a trained
   credit model. The current packages/migration compile in Oracle; the
   standalone authenticated integration test still needs to be run.
3. Run
   `Agrifin/Final/PLSQL/business_rules/13-authenticated-integration-tests.sql`
   only in a dedicated development schema. It exercises two-season eligibility,
   inactive-farmer rejection, loan-cap boundaries, risk-rate calculation,
   repayment schedule status, score recalculation, overpayment rejection, and
   audit immutability. Demo fixtures should be loaded before business-rule
   triggers because some are intentionally ineligible for a new loan. The test
   commits temporary setup and cleanup; immutable autonomous audit and
   harvest-price-deviation entries remain as test evidence.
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

## 5. Classmate playbook: gates for a different project

Use these gates in order **against that student's own approved project**.
Sections 2–4 above explain what happened in AgriFin; do not treat their
project-specific details or commands as requirements for another project. A
downstream phase is not complete just because a script ran once.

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
11. **Interface gate:** implement the interface required by the actual rubric
    and users; if it is a website, see the UI guidance below. Verify complete
    user flows against the API and database, not just a successful page load.
12. **Demo gate:** demonstrate a normal case, an invalid/unauthorized case, a
     report/chart, a prediction, and a safe AI query when those features are in
     the approved scope; explain the implementation without relying on the
     assistant to answer technical questions.

For each gate, ask the AI helper to report **evidence, uncertainty, blockers,
and the next smallest action**. Require it to distinguish facts from
assumptions.

### 5.1 Big Data parity checklist

The goal is for each student to complete the same **end-to-end Big Data
workflow**, when required by their own rubric—not to copy AgriFin's Rwanda
dataset, crop/price analysis, screening threshold, model winner, forecast,
chatbot answers, or counts. The agent should mark each item **required,
optional, or not applicable** using that student's official requirements and
proposal, explain any omission, and produce evidence for each applicable item:

1. **Find and profile the real source:** record its provider, license/terms,
   download date, file path, row count, fields, units, date coverage, update
   frequency, and known limitations. Preserve an untouched source copy and
   provenance. Meet the rubric's real-data volume using genuine source rows;
   never pad a dataset with invented records to meet a threshold.
2. **Inspect before modeling:** measure actual headers and types, missingness,
   duplicates, keys, valid ranges, categorical values, outliers, and
   cross-file relationships. Resolve proposal-versus-data discrepancies from
   evidence and explain any limitation.
3. **Design a traceable pipeline:** define raw/staging and normalized or
   analytical structures that fit the student's domain; make transformations
   reproducible and testable; retain source-row traceability; and record
   rejected or screened rows with reasons rather than silently discarding them.
4. **Load and reconcile:** implement the required Oracle load technique
   (including PL/SQL `BULK COLLECT`/`FORALL` when the rubric requires it), test
   small batches and failure paths first, then reconcile source, accepted,
   rejected, staging, and target counts. Verify keys, duplicates, orphans,
   rerun/idempotency behavior, and incremental/full-load rules where relevant.
5. **Produce reproducible EDA:** keep the SQL/notebook/scripts that generate
   the analysis; include relevant charts and at least three evidence-backed
   findings when required by the rubric. Each finding must point to the query
   or calculation that supports it.
6. **Evaluate predictions honestly:** when prediction is required and suitable
   data exists, compare a simple baseline with at least two suitable models,
   use a split that respects time/order when the data is temporal, explain
   metrics and leakage controls, and persist predictions only if the design or
   rubric calls for it. Report measured results from that student's own run;
   forecasts are not observed facts.
7. **Implement the AI feature separately from predictive ML:** if required,
   connect natural-language questions only to approved, least-privilege
   read-only views; restrict queries and result sizes; document privacy
   boundaries; and test in-scope, out-of-scope, and sensitive questions.
   Database grants—not prompt wording alone—must enforce read-only access.

Do not claim a stage is complete from code inspection alone: show the
corresponding dataset evidence, test, database query/result, saved analysis, or
demonstration. If a requirement cannot be satisfied with the available source
or environment, explain the blocker and ask for a project-appropriate
alternative instead of substituting AgriFin assumptions.

### 5.2 Choose and build the interface for the actual project

The rubric awards marks for an **easy interface**; it does not require Django
or React. Neither framework is inherently necessary for a beautiful interface:
React builds the browser UI, while Django is a server-side framework/API layer.
Visual quality comes from a coherent design and well-finished user flows, not
from choosing a particular framework.

If a website fits the approved proposal and team skills, **React with
TypeScript plus a Django JSON API is the recommended option for a project that
needs a rich, role-aware web application**. It is the stack used by AgriFin,
not a mandate. The agent must first check the rubric, existing repository,
deployment environment, and team constraints; if that stack adds unjustified
complexity or conflicts with requirements, choose and explain a simpler
appropriate alternative. A PL/SQL menu is also valid if it satisfies the
official rubric and the users' needs.

For any chosen website, design the UI from the student's own roles and
proposal-specific workflows:

- Define each role's pages and permitted actions; do not import AgriFin roles,
  screens, or workflows.
- Use a consistent layout, typography, spacing, color palette, and reusable
  components. Provide responsive layouts, keyboard-accessible controls, useful
  labels, and clear focus states.
- Include polished loading, empty, success, validation, and error states. Keep
  navigation usable and the sign-out control reachable even on long pages.
- Build the flows that demonstrate the actual project: forms and input
  validation, searchable/filterable records where useful, relevant summaries
  and charts, and reports/exports only when justified by the requirements.
- Keep authorization, data scoping, and business-rule enforcement on trusted
  server/database layers. The browser must not connect directly to Oracle or
  be the only enforcement point for a business rule.
- Specify and test the API contract between frontend and backend. For a
  Django/React split, Django should expose authenticated, validated JSON
  endpoints; React should consume those endpoints and render the interface.
  Keep PL/SQL as the authority for required database business rules.
- Test complete role-specific flows, including denied/invalid actions and
  narrow-screen behavior. A dashboard with attractive cards but no working
  end-to-end behavior is not a finished interface.

## 6. Starter prompt for an AI project helper

Copy this prompt into the AI coding agent while it is open in the classmate's
own repository. Provide the student's approved proposal, official rubric,
source-data location, and any instructor feedback if they are not already
available in that workspace:

> You are helping me complete **my individual final project**, not AgriFin and
> not another student's project. Work only in the repository that is currently
> open. First verify its root and inspect its Git status; do not modify this
> guide's AgriFin repository or copy its files, code, database design, data,
> UI, business rules, thresholds, credentials, or measured results. AgriFin
> may be mentioned only as a process example; none of its project facts apply
> to my work unless independently supported by my own approved requirements.
>
> Read my official assignment requirements, approved proposal, instructor
> feedback, README, source tree, and relevant existing tests before planning.
> Treat those documents and my actual project files as the source of truth.
> If an essential document or project decision is missing, identify what is
> missing and ask focused questions; do not fill the gap with AgriFin
> assumptions. If the documents conflict, show the conflict and ask me which
> approved direction to follow.
>
> Start by reporting: (1) the project name and problem as stated in my
> proposal, (2) the rubric requirements and acceptance evidence, (3) what is
> already implemented and verified in my repository/database, (4) gaps,
> uncertainties, and blockers, and (5) a sequenced, project-specific plan to
> the final demonstration/submission. Do not claim something works just
> because a file exists. Distinguish inspected facts, test results, and
> assumptions. Ask me only for decisions that genuinely block safe or correct
> progress.
>
> Implement the work in small, connected steps based on that plan. For every
> requirement, identify its implementation layer and how it will be tested.
> Use my project's actual domain, users, business rules, data source, and
> approved scope. Preserve source data and provenance; use real data for
> required analysis, and label any synthetic demonstration data clearly.
> Follow the rubric's Oracle, PL/SQL, ETL, analytics, AI, interface, testing,
> and documentation requirements where they apply; do not add unrelated
> features just because another project has them.
>
> For the Big Data work, explicitly assess and complete each applicable stage:
> source/license/provenance and dataset profiling; data-quality inspection;
> traceable raw/staging and deterministic transformations; reject logging;
> the rubric-required Oracle bulk-load path and count reconciliation;
> reproducible EDA with evidence-backed charts/findings; baseline-versus-model
> comparison and honest prediction evaluation when required; and, separately,
> a least-privilege view-only natural-language AI feature when required. For
> every stage, label it required, optional, or not applicable based on my
> rubric, give the reason, and retain evidence from my own data and run. Never
> copy AgriFin's dataset, cleaning rules, thresholds, results, predictions, or
> chatbot outputs.
>
> For the interface, first determine what the rubric and my users actually
> need. Django and React are not mandatory and do not by themselves make a UI
> beautiful. If a rich website is appropriate, prefer React/TypeScript for the
> frontend and a Django JSON API when Python/Django fits the existing project;
> explain any alternative. Build a cohesive, responsive and accessible design
> with role-appropriate navigation, working forms/data flows, and explicit
> loading, empty, success, and error states. Connect it to the real backend and
> verify complete user journeys. Keep authorization and business rules out of
> the browser; required PL/SQL rules must be enforced in the database.
>
> Before any Oracle/database write, explain the exact target, objects/data
> affected, transaction/rollback behavior, and verification query, then get my
> approval. Use a development schema and least-privilege accounts. Never ask
> me to reveal secrets; never print or commit credentials. Run focused tests,
> builds, and checks for each change, then the relevant regression suite.
> Report exact commands and results, blockers, known limitations, and the
> next action. Finish only when each applicable rubric requirement has
> evidence and I have a reproducible demo and submission checklist.

## 7. Final practical advice

- Work from the approved proposal and rubric, not a copied implementation.
- Keep the AI agent in the classmate's own repository; the AgriFin chronology
  is a case study, not code or requirements to port.
- Choose Django/React only when they fit the student's rubric and project;
  neither is a prerequisite for a polished, usable interface.
- Keep a dated evidence log in your report or Git history: command, query,
  result, and what it proves.
- Run tests before writing to Oracle; verify counts after writes.
- Use a dedicated least-privilege account for AI, and satisfy the rubric's
  view-only boundary rather than relying solely on prompt instructions.
- Do not describe a forecast as a fact, a screen as a final eligibility
  decision, or a local model as something your project trained.
- Keep project-specific assumptions—data thresholds, seasonal boundaries,
  loan rules, and market geography—explicit and instructor-approved.

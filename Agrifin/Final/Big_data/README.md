# AgriFin Big Data

The folder is organized by workflow:

- `etl/` — Oracle connection settings, WFP transformation, loading, and
  incremental pipeline.
- `eda_ml/` — source inspection, the EDA/ML notebook and report, and forecast
  implementation.
- `ai_assistant/` — local read-only AI Analyst CLI and notebook.
- `Tests/` — focused automated tests.
- `requirements.txt` — Python dependencies.
- `.env` — local-only credentials and model settings; this file is ignored by
  Git and stays at this folder's root so all workflows can load it.

Run commands from the repository root in PowerShell:

```powershell
C:\Python314\python.exe -m pip install -r Agrifin\Final\Big_data\requirements.txt
C:\Python314\python.exe -m unittest discover -s Agrifin\Final\Big_data\Tests -v
C:\Python314\python.exe -m Agrifin.Final.Big_data.etl.pipeline
C:\Python314\python.exe Agrifin\Final\Big_data\ai_assistant\ai_chatbot.py
```

The ETL pipeline writes to Oracle. Review the configured database and current
row counts before running it. Apply `Agrifin/Final/PLSQL/etl/03-transform-errors.sql`
once as the schema owner before the first load. Invalid individual source rows
are retained in the raw snapshot and recorded in `WFP_TRANSFORM_ERRORS`; valid
rows continue through normalization. Missing source files, missing required
columns, and an unusable market registry still stop the load because they are
file-level problems.

The local AI Analyst uses the Oracle connection configured in this folder's
ignored `.env` and a local Ollama model. For the class setup, configure
`AI_ORACLE_USER=LECTURER`, set `AI_ORACLE_PASSWORD` from the `LECTURER` entry in
the root `.credentials` file, set `AI_ORACLE_DSN` to the same DSN as
`ORACLE_DSN`, and use `AI_ORACLE_SCHEMA=LECTURER`. It discovers tables and
views in that schema directly; it does not depend on the old curated `V_AI_*`
views. It excludes application credential/session tables and the internal
database-tools log. Generated SQL is restricted to one `SELECT`, each Oracle
transaction is read-only, and results sent to the model are capped at 100 rows.
The `LECTURER` account itself has broader Oracle privileges, so keep its
credentials local and never place them in source control or frontend code.

Open `eda_ml/eda_and_ml.ipynb` or `ai_assistant/ai_chatbot.ipynb` in VS Code
for the interactive notebooks.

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
file-level problems. The AI Analyst requires its dedicated read-only Oracle
account and a running local Ollama model.

The chatbot query planner and Oracle `AGRIFIN_AI_READONLY` role are restricted
to curated `V_AI_*` views. Apply
`PLSQL/ai_assistant/04-ai-read-only-views.sql` before
`PLSQL/ai_assistant/07-ai-security.sql`; the security script removes older
object grants from the AI user and role before granting `SELECT` on those
views. Do not grant the AI account direct table privileges or use the
schema-owner account for chatbot queries. Apply the script and confirm effective
Oracle grants in a development schema before claiming the deployed AI path is
view-only.

Open `eda_ml/eda_and_ml.ipynb` or `ai_assistant/ai_chatbot.ipynb` in VS Code
for the interactive notebooks.

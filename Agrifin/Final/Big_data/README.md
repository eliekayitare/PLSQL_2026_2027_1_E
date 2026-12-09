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
row counts before running it. The AI Analyst requires its dedicated read-only
Oracle account and a running local Ollama model.

Open `eda_ml/eda_and_ml.ipynb` or `ai_assistant/ai_chatbot.ipynb` in VS Code
for the interactive notebooks.

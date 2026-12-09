# applies sql\fix_run.sql, then re-runs notebook 04 (chatbot)
& (Join-Path $PSScriptRoot 'run_sql.ps1') fix_run.sql
& (Join-Path $PSScriptRoot 'run_all_notebooks.ps1') -Only '04_ask_your_system.ipynb'

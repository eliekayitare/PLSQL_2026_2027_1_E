# applies sql\fix_run.sql, then re-runs notebooks 02 (charts) and 04 (chatbot)
& (Join-Path $PSScriptRoot 'run_sql.ps1') fix_run.sql
& (Join-Path $PSScriptRoot 'run_all_notebooks.ps1') -Only '02_answers_charts_findings.ipynb', '04_ask_your_system.ipynb'

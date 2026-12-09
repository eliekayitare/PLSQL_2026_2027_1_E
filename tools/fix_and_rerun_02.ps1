# applies sql\fix_run.sql, then re-runs notebook 02 only
& (Join-Path $PSScriptRoot 'run_sql.ps1') fix_run.sql
& (Join-Path $PSScriptRoot 'run_all_notebooks.ps1') -Only '02_answers_charts_findings.ipynb'

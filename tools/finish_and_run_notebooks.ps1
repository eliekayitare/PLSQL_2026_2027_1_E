# 1) applies sql\fix_run.sql   2) runs all notebooks against Oracle
& (Join-Path $PSScriptRoot 'run_sql.ps1') fix_run.sql
& (Join-Path $PSScriptRoot 'run_all_notebooks.ps1')

# =====================================================================
# build_all.ps1 - rebuilds the whole project from zero, end to end.
#   1. schema, packages, triggers, views   (sql/00_build_schema.sql)
#   2. reshape the 5 NISR workbooks -> etl/nisr_long.csv   (python)
#   3. SQL*Loader -> STG_NISR_RAW
#   4. PL/SQL ETL + forecasts               (sql/12_load_and_forecast.sql)
#   5. demo data + all rule / role tests    (sql/10_demo_data_and_tests.sql)
#   6. re-run the notebook (charts, findings, AI)   (-Notebook switch)
# Usage (PowerShell, from the project folder):
#   .\build_all.ps1            or    .\build_all.ps1 -Notebook
# =====================================================================
param([switch]$Notebook)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

# password: from $env:AGRI_DB_PASSWORD, otherwise asked once (never stored in the code)
if (-not $env:AGRI_DB_PASSWORD) {
    $sec = Read-Host 'Oracle password for danny@xepdb1' -AsSecureString
    $env:AGRI_DB_PASSWORD = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
        [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec))
}
$conn    = "danny/$($env:AGRI_DB_PASSWORD)@//localhost:1521/xepdb1"
# Oracle bin folder: taken from wherever sqlplus.exe is on PATH
$oraBin  = Split-Path (Get-Command sqlplus.exe -ErrorAction Stop).Source
# python: $env:AGRI_PYTHON if set, else the project .venv, else whatever 'python' is on PATH
$python  = $env:AGRI_PYTHON
if (-not $python) {
    $python = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'
    if (-not (Test-Path $python)) { $python = (Get-Command python -ErrorAction Stop).Source }
}
New-Item -ItemType Directory -Force logs | Out-Null

function Invoke-SqlFile($file, $log) {
    Write-Host ">> $file"
    Push-Location sql
    cmd /c "`"$oraBin\sqlplus.exe`" -s $conn @$file < NUL > ..\logs\$log 2>&1"
    Pop-Location
    Select-String -Path "logs\$log" -Pattern 'ORA-|PLS-|SP2-' | Select-Object -First 5
}

Invoke-SqlFile '00_build_schema.sql' '1_build_schema.log'

Write-Host '>> unpivot NISR workbooks'
& $python python\unpivot_nisr.py data etl\nisr_long.csv

Write-Host '>> SQL*Loader -> STG_NISR_RAW'
& "$oraBin\sqlldr.exe" $conn control=etl\stg_nisr_raw.ctl log=etl\stg_nisr_raw.log silent=header,feedback
Select-String -Path etl\stg_nisr_raw.log -Pattern 'successfully loaded|Total logical records'

Invoke-SqlFile '12_load_and_forecast.sql' '2_load_and_forecast.log'
Invoke-SqlFile '10_demo_data_and_tests.sql' '3_demo_and_tests.log'

if ($Notebook) {
    Write-Host '>> notebook (charts, findings, AI) - takes a few minutes'
    Push-Location notebook
    & $python -m jupyter nbconvert --to notebook --execute --inplace --ExecutePreprocessor.timeout=900 analysis.ipynb
    Pop-Location
}
Write-Host 'Done. Logs are in the logs\ folder.'

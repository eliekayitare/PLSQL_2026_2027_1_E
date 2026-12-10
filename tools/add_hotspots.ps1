# Adds the hotspot finder to the database (sql\fix_run.sql -> 17_hotspots.sql),
# re-runs the demo tests, then runs notebook 05 (hotspot map). About 2 minutes.
. (Join-Path $PSScriptRoot 'common.ps1')
& (Join-Path $PSScriptRoot 'run_sql.ps1') fix_run.sql
& (Join-Path $PSScriptRoot 'run_sql.ps1') 16_demo_tests.sql
$venv = Join-Path $env:USERPROFILE 'rsams_venv'
Set-Location (Join-Path $Root 'notebooks')
$log = Join-Path $LogDir 'notebooks.log'
"run started $(Get-Date -Format s) (notebook 05 only)" | Set-Content $log
Write-Host 'Running 05_hotspots.ipynb ...' -ForegroundColor Cyan
cmd /c "`"$venv\Scripts\python.exe`" -m jupyter nbconvert --to notebook --execute --inplace --ExecutePreprocessor.timeout=1800 05_hotspots.ipynb 2>&1" | Tee-Object -FilePath $log -Append
"exit code $LASTEXITCODE for 05_hotspots.ipynb" | Tee-Object -FilePath $log -Append
Write-Host 'Done. Restart run_app.bat to see the new Hotspot map page.' -ForegroundColor Green

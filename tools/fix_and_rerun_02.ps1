# applies sql\fix_run.sql, then re-runs ONLY notebook 04 (chatbot), about 4 minutes
. (Join-Path $PSScriptRoot 'common.ps1')
& (Join-Path $PSScriptRoot 'run_sql.ps1') fix_run.sql
$venv = Join-Path $env:USERPROFILE 'rsams_venv'
$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
if ((Test-Path $ollama) -and -not (Get-Process ollama -ErrorAction SilentlyContinue)) { Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden; Start-Sleep 5 }
Set-Location (Join-Path $Root 'notebooks')
$log = Join-Path $LogDir 'notebooks.log'
"run started $(Get-Date -Format s) (notebook 04 only)" | Set-Content $log
Write-Host 'Running 04_ask_your_system.ipynb ...' -ForegroundColor Cyan
cmd /c "`"$venv\Scripts\python.exe`" -m jupyter nbconvert --to notebook --execute --inplace --ExecutePreprocessor.timeout=1800 04_ask_your_system.ipynb 2>&1" | Tee-Object -FilePath $log -Append
"exit code $LASTEXITCODE for 04_ask_your_system.ipynb" | Tee-Object -FilePath $log -Append
Write-Host 'Done. Log: logs\notebooks.log' -ForegroundColor Green

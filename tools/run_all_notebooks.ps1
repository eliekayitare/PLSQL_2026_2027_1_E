param([string[]]$Only)
# Runs the 4 notebooks top to bottom against the Oracle database and saves their outputs.
# Notebook 04 asks the chatbot 6 questions, so this takes about 10 minutes.
# Optional: pass notebook names to run only those, e.g. run_all_notebooks.ps1 02_answers_charts_findings.ipynb
. (Join-Path $PSScriptRoot 'common.ps1')
$venv = Join-Path $env:USERPROFILE 'rsams_venv'
$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
if ((Test-Path $ollama) -and -not (Get-Process ollama -ErrorAction SilentlyContinue)) { Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden; Start-Sleep 5 }
Set-Location (Join-Path $Root 'notebooks')
$log = Join-Path $LogDir 'notebooks.log'
"run started $(Get-Date -Format s)" | Set-Content $log
$all = '01_eda_profiling.ipynb', '02_answers_charts_findings.ipynb', '03_prediction.ipynb', '04_ask_your_system.ipynb', '05_hotspots.ipynb'
if ($Only) { $all = $Only }
foreach ($nb in $all) {
  Write-Host "Running $nb ..." -ForegroundColor Cyan
  cmd /c "`"$venv\Scripts\python.exe`" -m jupyter nbconvert --to notebook --execute --inplace --ExecutePreprocessor.timeout=1800 $nb 2>&1" | Tee-Object -FilePath $log -Append
  "exit code $LASTEXITCODE for $nb" | Tee-Object -FilePath $log -Append
}
Write-Host 'Done. Log: logs\notebooks.log' -ForegroundColor Green

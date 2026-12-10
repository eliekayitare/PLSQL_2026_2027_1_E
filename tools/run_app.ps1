# Starts Ollama (if installed) and the RSAMS website on http://localhost:8501
. (Join-Path $PSScriptRoot 'common.ps1')
$venv = Join-Path $env:USERPROFILE 'rsams_venv'
$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
if ((Test-Path $ollama) -and -not (Get-Process ollama -ErrorAction SilentlyContinue)) {
  Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden
}
Set-Location $Root
# if an older copy of the website is still running, stop it first (otherwise port 8501 and the log are busy)
$old = Get-NetTCPConnection -LocalPort 8501 -State Listen -ErrorAction SilentlyContinue
foreach ($c in $old) {
  Write-Host "Stopping the old website (process $($c.OwningProcess))..." -ForegroundColor Yellow
  Stop-Process -Id $c.OwningProcess -Force -ErrorAction SilentlyContinue
}
if ($old) { Start-Sleep 2 }
# a new log file every run, so it can never be locked by an old window
$log = Join-Path $LogDir ("app_{0:yyyyMMdd_HHmmss}.log" -f (Get-Date))
Start-Job { Start-Sleep 6; Start-Process 'http://localhost:8501' } | Out-Null
Write-Host 'RSAMS website: http://localhost:8501  (keep this window open; Ctrl+C stops it)' -ForegroundColor Green
# run through cmd so Streamlit's normal log lines are not shown as red PowerShell errors
cmd /c "`"$venv\Scripts\python.exe`" -m streamlit run app\streamlit_app.py 2>&1" | Tee-Object -FilePath $log

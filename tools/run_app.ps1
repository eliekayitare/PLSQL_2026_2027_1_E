# Starts Ollama (if installed) and the RSAMS website on http://localhost:8501
. (Join-Path $PSScriptRoot 'common.ps1')
$venv = Join-Path $env:USERPROFILE 'rsams_venv'
$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
if ((Test-Path $ollama) -and -not (Get-Process ollama -ErrorAction SilentlyContinue)) {
  Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden
}
Set-Location $Root
& "$venv\Scripts\python.exe" -m streamlit run app\streamlit_app.py --server.headless false 2>&1 | Tee-Object -FilePath (Join-Path $LogDir 'app.log')

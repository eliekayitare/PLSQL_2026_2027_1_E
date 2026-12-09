# Installs Python 3.12 + the project libraries (virtual env outside OneDrive)
# and Ollama + the local chatbot model. Log: logs\setup_python_ai.txt
. (Join-Path $PSScriptRoot 'common.ps1')
$log  = Join-Path $LogDir 'setup_python_ai.txt'
$venv = Join-Path $env:USERPROFILE 'rsams_venv'
Start-Transcript -Path $log -Force | Out-Null

$freeGB = [math]::Round((Get-PSDrive C).Free / 1GB, 1)
Write-Host "Free space on C: $freeGB GB"
$model = if ($freeGB -lt 4.5) { 'qwen2.5:1.5b' } else { 'qwen2.5:3b' }
Write-Host "Chatbot model chosen: $model"

# ---- Python -------------------------------------------------------------
$py = Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python3*\python.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
if (-not $py) {
  Write-Host 'Installing Python 3.12 (winget, current user only)...' -ForegroundColor Cyan
  winget install --id Python.Python.3.12 --scope user --silent --accept-package-agreements --accept-source-agreements
  $py = Get-ChildItem "$env:LOCALAPPDATA\Programs\Python\Python3*\python.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
}
if (-not $py) { Write-Host 'Python install failed - see log' -ForegroundColor Red; Stop-Transcript; exit 1 }
Write-Host "Python: $($py.FullName)"
if (-not (Test-Path "$venv\Scripts\python.exe")) { & $py.FullName -m venv $venv }
& "$venv\Scripts\python.exe" -m pip install --upgrade pip --quiet
& "$venv\Scripts\python.exe" -m pip install -r (Join-Path $Root 'requirements.txt') --quiet
& "$venv\Scripts\python.exe" -m ipykernel install --user --name rsams --display-name "Python (RSAMS)" 2>$null
& "$venv\Scripts\python.exe" -c "import oracledb, streamlit, pandas, sklearn; print('libraries OK', streamlit.__version__)"

# ---- Ollama -------------------------------------------------------------
$ollama = "$env:LOCALAPPDATA\Programs\Ollama\ollama.exe"
if (-not (Test-Path $ollama)) {
  Write-Host 'Installing Ollama...' -ForegroundColor Cyan
  winget install --id Ollama.Ollama --silent --accept-package-agreements --accept-source-agreements
}
if (-not (Test-Path $ollama)) { $c = Get-Command ollama -ErrorAction SilentlyContinue; if ($c) { $ollama = $c.Source } }
if (Test-Path $ollama) {
  if (-not (Get-Process ollama -ErrorAction SilentlyContinue)) { Start-Process $ollama -ArgumentList 'serve' -WindowStyle Hidden; Start-Sleep 5 }
  Write-Host "Downloading model $model (about 1-2 GB)..." -ForegroundColor Cyan
  & $ollama pull $model
  & $ollama list
  # remember the model in .env
  $envFile = Join-Path $Root '.env'
  if (Test-Path $envFile) { (Get-Content $envFile) -replace '^OLLAMA_MODEL=.*', "OLLAMA_MODEL=$model" | Set-Content $envFile -Encoding ascii }
} else { Write-Host 'Ollama install failed - see log' -ForegroundColor Red }

Write-Host "Free space left on C: $([math]::Round((Get-PSDrive C).Free / 1GB, 1)) GB"
Write-Host 'Setup finished. Start the website with tools\run_app.bat' -ForegroundColor Green
Stop-Transcript | Out-Null

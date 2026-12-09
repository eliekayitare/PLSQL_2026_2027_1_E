# Opens Jupyter on the notebooks folder (uses the RSAMS virtual env)
. (Join-Path $PSScriptRoot 'common.ps1')
$venv = Join-Path $env:USERPROFILE 'rsams_venv'
Set-Location (Join-Path $Root 'notebooks')
& "$venv\Scripts\python.exe" -m jupyter notebook

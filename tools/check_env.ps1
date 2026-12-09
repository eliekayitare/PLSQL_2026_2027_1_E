# Writes logs\env_check.txt: what is installed on this PC
. (Join-Path $PSScriptRoot 'common.ps1')
$log = Join-Path $LogDir 'env_check.txt'
& {
  "checked: $(Get-Date -Format s)"
  "windows: $((Get-CimInstance Win32_OperatingSystem).Caption)"
  "ram_gb : $([math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory/1GB,1))"
  "cpu    : $((Get-CimInstance Win32_Processor | Select-Object -First 1).Name)"
  "free C : $([math]::Round((Get-PSDrive C).Free/1GB,1)) GB"
  "--- commands ---"
  foreach ($c in 'sqlplus','python','py','pip','git','ollama','java','winget') {
    $p = Get-Command $c -ErrorAction SilentlyContinue
    "{0,-8}: {1}" -f $c, $(if ($p) { $p.Source } else { 'NOT FOUND' })
  }
  "sqlplus found at: $(Find-SqlPlus)"
  "--- python versions ---"
  Get-ChildItem "$env:LOCALAPPDATA\Programs\Python" -Directory -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }
  try { & py -0p 2>&1 } catch { 'py launcher not available' }
  "--- oracle services ---"
  Get-Service | Where-Object { $_.Name -match 'Oracle' } | ForEach-Object { "{0,-40} {1}" -f $_.Name, $_.Status }
  "--- oracle homes ---"
  Get-ChildItem 'C:\app' -Directory -Recurse -Depth 3 -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'dbhome' } | ForEach-Object { $_.FullName }
  "--- listener ---"
  $l = Get-Command lsnrctl -ErrorAction SilentlyContinue
  if ($l) { & lsnrctl status 2>&1 | Select-String 'Service|Listening|ready' } else { 'lsnrctl not found' }
  "--- sql developer ---"
  Get-ChildItem "$env:USERPROFILE\Downloads","$env:USERPROFILE\Desktop","C:\Program Files","C:\" -Filter 'sqldeveloper.exe' -Recurse -Depth 3 -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }
  "--- git config ---"
  try { & git config --global user.name 2>&1; & git config --global user.email 2>&1 } catch { 'git not available' }
} *>&1 | Out-File $log -Encoding utf8
Write-Host "Saved $log"

# Runs one SQL script as RSAMS using the password saved in .env by build_database.bat
# usage: run_sql.ps1 <script under sql\>   -> log in logs\<script>.log
param([Parameter(Mandatory = $true)][string]$Script)
. (Join-Path $PSScriptRoot 'common.ps1')
$envFile = Join-Path $Root '.env'
if (-not (Test-Path $envFile)) { Write-Host '.env not found - run build_database.bat first' -ForegroundColor Red; exit 1 }
$cfg = @{}
Get-Content $envFile | Where-Object { $_ -match '^\s*([A-Z_]+)\s*=\s*(.*)$' } | ForEach-Object { $cfg[$Matches[1]] = $Matches[2].Trim() }
$pw  = $cfg['RSAMS_OWNER_PASSWORD']; $apw = $cfg['RSAMS_ANALYST_PASSWORD']; if (-not $apw) { $apw = $pw }
$dsn = $cfg['ORACLE_DSN']
$sqlplus = Find-SqlPlus
$name = [IO.Path]::GetFileNameWithoutExtension($Script)
$wrapper = Join-Path $env:TEMP "rsams_$name.sql"
@"
SET VERIFY OFF
SET DEFINE ON
SET SERVEROUTPUT ON SIZE UNLIMITED
DEFINE admin_pw   = "$pw"
DEFINE officer_pw = "$pw"
DEFINE analyst_pw = "$apw"
@"$Root\sql\$Script"
EXIT
"@ | Set-Content -Path $wrapper -Encoding ascii
Write-Host "Running sql\$Script as RSAMS ..." -ForegroundColor Cyan
& $sqlplus -L -S "rsams/$pw@$dsn" "@$wrapper" 2>&1 | Tee-Object -FilePath (Join-Path $LogDir "$name.log")
Remove-Item $wrapper -ErrorAction SilentlyContinue
Write-Host "Log saved to logs\$name.log" -ForegroundColor Green

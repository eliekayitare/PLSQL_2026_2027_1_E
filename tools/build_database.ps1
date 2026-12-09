# Builds the whole Oracle side: users (as SYSTEM), schema, packages, triggers,
# views, app users and the ETL load (as RSAMS). Output: logs\build_*.log
. (Join-Path $PSScriptRoot 'common.ps1')
$sqlplus = Find-SqlPlus
if (-not $sqlplus) { Write-Host 'sqlplus.exe not found - is Oracle XE installed?' -ForegroundColor Red; exit 1 }
$dsn = if ($env:ORACLE_DSN) { $env:ORACLE_DSN } else { 'localhost:1521/XEPDB1' }

Write-Host "RSAMS database build  (database: $dsn)" -ForegroundColor Cyan
$sysPw = Read-Plain 'Oracle SYSTEM password (just press Enter if you do not know it: Windows login is used instead)'
do {
  $pw = Read-Plain 'Choose ONE password for the RSAMS accounts and app users (8+ chars, letters AND digits, no symbols)'
  $ok = $pw -match '^[A-Za-z][A-Za-z0-9]{7,29}$' -and $pw -match '[0-9]'
  if (-not $ok) { Write-Host 'Not valid: start with a letter, 8-30 letters/digits, at least one digit.' -ForegroundColor Yellow }
} until ($ok)

$step1 = Join-Path $env:TEMP 'rsams_step1.sql'
$container = if ([string]::IsNullOrEmpty($sysPw)) { 'ALTER SESSION SET CONTAINER = XEPDB1;' } else { '' }
@"
SET VERIFY OFF
$container
SET DEFINE ON
DEFINE owner_pw = "$pw"
DEFINE app_pw   = "$pw"
DEFINE ai_pw    = "$pw"
DEFINE data_dir = "C:\rsams_data"
@"$Root\sql\00_setup_users.sql"
EXIT
"@ | Set-Content -Path $step1 -Encoding ascii

$step2 = Join-Path $env:TEMP 'rsams_step2.sql'
@"
SET VERIFY OFF
SET DEFINE ON
DEFINE admin_pw   = "$pw"
DEFINE officer_pw = "$pw"
DEFINE analyst_pw = "$pw"
@"$Root\sql\run_all.sql"
EXIT
"@ | Set-Content -Path $step2 -Encoding ascii

Write-Host 'Step 1/2: creating database users (SYSTEM)...' -ForegroundColor Cyan
if ([string]::IsNullOrEmpty($sysPw)) {
  # OS authentication: works for the Windows user that installed Oracle (member of ORA_DBA)
  $env:ORACLE_SID = 'XE'
  & $sqlplus -L -S "/ as sysdba" "@$step1" 2>&1 | Tee-Object -FilePath (Join-Path $LogDir 'build_00_users.log')
} else {
  & $sqlplus -L -S "system/$sysPw@$dsn" "@$step1" 2>&1 | Tee-Object -FilePath (Join-Path $LogDir 'build_00_users.log')
}
if ($LASTEXITCODE -ne 0) { Write-Host 'Step 1 failed - see logs\build_00_users.log' -ForegroundColor Red; Remove-Item $step1,$step2; exit 1 }

Write-Host 'Step 2/2: schema, PL/SQL, views, users and ETL load (2-5 minutes)...' -ForegroundColor Cyan
& $sqlplus -L -S "rsams/$pw@$dsn" "@$step2" 2>&1 | Tee-Object -FilePath (Join-Path $LogDir 'build_01_all.log')
Remove-Item $step1,$step2 -ErrorAction SilentlyContinue

# credentials for the Python app / notebooks (git-ignored)
@"
ORACLE_DSN=$dsn
RSAMS_OWNER_USER=rsams
RSAMS_OWNER_PASSWORD=$pw
RSAMS_APP_USER=rsams_app
RSAMS_APP_PASSWORD=$pw
RSAMS_AI_USER=rsams_ai
RSAMS_AI_PASSWORD=$pw
RSAMS_ANALYST_USER=analyst1
RSAMS_ANALYST_PASSWORD=$pw
OLLAMA_URL=http://localhost:11434
OLLAMA_MODEL=qwen2.5:3b
"@ | Set-Content -Path (Join-Path $Root '.env') -Encoding ascii
Write-Host 'Done. Logs are in the logs folder; credentials saved to .env (not committed).' -ForegroundColor Green

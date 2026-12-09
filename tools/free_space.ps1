# Frees disk space on C: - asks before deleting EACH item (type y to delete, anything else keeps it)
$ErrorActionPreference = 'SilentlyContinue'
function SizeGB($p) { [math]::Round(((Get-ChildItem $p -Recurse -Force -File | Measure-Object Length -Sum).Sum + 0) / 1GB, 2) }
$dl = Join-Path $env:USERPROFILE 'Downloads'
$candidates = @()
foreach ($pat in 'OracleXE213_Win64*', 'OWASP_Broken_Web_Apps_VM*', 'jdk-25_windows-x64_bin*', 'sqldeveloper-24.3.1.347.1826-x64.zip') {
  Get-ChildItem $dl -Filter $pat -Force | ForEach-Object { $candidates += $_.FullName }
}
$candidates += $env:TEMP                                   # temporary files (always safe)
$candidates += (Join-Path $env:LOCALAPPDATA 'pip\Cache')   # pip download cache (safe)
Write-Host "Free space on C: before: $([math]::Round((Get-PSDrive C).Free/1GB,1)) GB`n" -ForegroundColor Cyan
foreach ($c in $candidates) {
  if (-not (Test-Path $c)) { continue }
  $gb = SizeGB $c
  $isTemp = ($c -eq $env:TEMP -or $c -like '*pip\Cache')
  $label = if ($isTemp) { "$c  (contents only)" } else { $c }
  $ans = Read-Host "Delete $label  [$gb GB] ? (y/n)"
  if ($ans -eq 'y') {
    if ($isTemp) { Get-ChildItem $c -Force | Remove-Item -Recurse -Force } else { Remove-Item $c -Recurse -Force }
    Write-Host '   deleted' -ForegroundColor Green
  } else { Write-Host '   kept' }
}
$rb = Read-Host "`nEmpty the Recycle Bin too? (y/n)"
if ($rb -eq 'y') { Clear-RecycleBin -Force; Write-Host '   emptied' -ForegroundColor Green }
Write-Host "`nFree space on C: now: $([math]::Round((Get-PSDrive C).Free/1GB,1)) GB" -ForegroundColor Cyan

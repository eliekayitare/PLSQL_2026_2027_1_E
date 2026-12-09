# Shared helpers for the RSAMS setup scripts (dot-sourced)
$ErrorActionPreference = 'Continue'
$Root    = Resolve-Path (Join-Path $PSScriptRoot '..')
$LogDir  = Join-Path $Root 'logs'
New-Item -ItemType Directory -Force $LogDir | Out-Null

function Find-SqlPlus {
    $c = Get-Command sqlplus -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    $hit = Get-ChildItem -Path 'C:\app','C:\oracle','C:\oraclexe' -Filter sqlplus.exe -Recurse -ErrorAction SilentlyContinue |
           Select-Object -First 1
    if ($hit) { return $hit.FullName }
    return $null
}

function Read-Plain([string]$prompt) {
    $s = Read-Host -Prompt $prompt -AsSecureString
    return [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
}

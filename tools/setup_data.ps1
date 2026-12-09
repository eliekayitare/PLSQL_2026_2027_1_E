# Unzips the 3 DfT CSV files into C:\rsams_data with the names the external tables expect
. (Join-Path $PSScriptRoot 'common.ps1')
$target = 'C:\rsams_data'
$log = Join-Path $LogDir 'setup_data.txt'
& {
  New-Item -ItemType Directory -Force $target | Out-Null
  $zips = Get-ChildItem -Path (Join-Path $Root 'data\raw'), (Split-Path $Root) -Filter 'dft-road-casualty-statistics-*-2025*.zip' -ErrorAction SilentlyContinue
  $map = @{ 'collision' = 'collisions_2025.csv'; 'vehicle' = 'vehicles_2025.csv'; 'casualty' = 'casualties_2025.csv' }
  foreach ($k in $map.Keys) {
    $zip = $zips | Where-Object { $_.Name -match "statistics-$k-2025" } | Select-Object -First 1
    if (-not $zip) { "MISSING zip for $k"; continue }
    $tmp = Join-Path $env:TEMP "rsams_$k"
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Expand-Archive -Path $zip.FullName -DestinationPath $tmp -Force
    $csv = Get-ChildItem $tmp -Filter *.csv | Select-Object -First 1
    Copy-Item $csv.FullName (Join-Path $target $map[$k]) -Force
    "OK  $($map[$k])  <- $($zip.Name)"
  }
  # let the Oracle service account read the folder
  & icacls $target /grant '*S-1-5-32-545:(OI)(CI)RX' /T 2>&1 | Select-Object -Last 1
  & icacls $target /grant 'Everyone:(OI)(CI)M' 2>&1 | Select-Object -Last 1
  Get-ChildItem $target | ForEach-Object { "{0,-24} {1,12:N0} bytes" -f $_.Name, $_.Length }
} *>&1 | Tee-Object -FilePath $log

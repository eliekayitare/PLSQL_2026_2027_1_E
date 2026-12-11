param([string]$LauncherDirectory = (Get-Location).Path)
$ErrorActionPreference = 'Stop'
$desktop = [Environment]::GetFolderPath('DesktopDirectory')
$shell = New-Object -ComObject WScript.Shell
$link = $shell.CreateShortcut((Join-Path $desktop 'Social Engagement.lnk'))
$link.TargetPath = Join-Path $LauncherDirectory 'START_APP.bat'
$link.WorkingDirectory = $LauncherDirectory
$icon = Join-Path $LauncherDirectory 'launcher\social-engagement.ico'
if (Test-Path -LiteralPath $icon) { $link.IconLocation = $icon + ',0' }
$link.Description = 'Start the Social Engagement dashboard'
$link.Save()

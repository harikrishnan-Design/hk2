# SPDX-License-Identifier: GPL-3.0-or-later
# Sets up VIctory-NVIDIA with the laptop launcher in one go:
#   1. downloads VIctory-NVIDIA's scripts and source from its GitHub (it holds no game files);
#   2. adds the laptop files from github.com/harikrishnan-Design/hk2 in the right places;
#   3. puts three shortcuts on the Desktop: Play, Set page file, Laptop report;
#   4. opens the page victory.exe is downloaded from. It does not download victory.exe, the game or anything
#      of the game: you put victory.exe in your own game folder yourself.
# Run again later to update: the files are copied over the old ones; settings, saves and caches live in
# %LOCALAPPDATA%\victory and are not touched.
param(
    # Where to put it. Not given: D:\VIctory-NVIDIA if there is a D: drive, else C:\VIctory-NVIDIA.
    [string]$To = ''
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$victoryZip = 'https://codeload.github.com/trustno1-coder/VIctory-NVIDIA/zip/refs/heads/main'
$laptopZip = 'https://codeload.github.com/harikrishnan-Design/hk2/zip/refs/heads/claude/practical-einstein-wqm0sg'
$releasePage = 'https://github.com/trustno1-coder/VIctory-NVIDIA/releases/latest'

function Copy-Tree([string]$from, [string]$into) {
    # robocopy merges into what is there and keeps files it does not bring; 0 to 7 is success.
    & robocopy $from $into /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "copying $from to $into failed (robocopy $LASTEXITCODE)" }
}

if (-not $To) {
    $d = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='D:' AND DriveType=3" -ErrorAction SilentlyContinue
    $To = if ($d) { 'D:\VIctory-NVIDIA' } else { "$env:SystemDrive\VIctory-NVIDIA" }
}
if ((Test-Path -LiteralPath $To) -and -not (Test-Path -LiteralPath (Join-Path $To '.victory-root')) -and @(Get-ChildItem -LiteralPath $To -Force).Count) {
    Write-Host "$To exists and is not a VIctory-NVIDIA folder: nothing changed. Give another place: -To E:\VIctory-NVIDIA"
    exit 2
}

Write-Host ''
Write-Host "Setting up VIctory-NVIDIA with the laptop launcher in $To"
Write-Host ''
$tmp = Join-Path $env:TEMP ('victory-laptop-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force $tmp | Out-Null
try {
    Write-Host '  1/4  VIctory-NVIDIA (scripts and source, no game files) from github.com/trustno1-coder/VIctory-NVIDIA'
    Invoke-WebRequest -UseBasicParsing -Uri $victoryZip -OutFile (Join-Path $tmp 'victory.zip')
    Expand-Archive -LiteralPath (Join-Path $tmp 'victory.zip') -DestinationPath (Join-Path $tmp 'victory') -Force
    $src = Get-ChildItem -LiteralPath (Join-Path $tmp 'victory') -Directory | Select-Object -First 1
    if (-not $src -or -not (Test-Path -LiteralPath (Join-Path $src.FullName 'scripts\play-rig.ps1'))) { throw 'the VIctory-NVIDIA download has no scripts\play-rig.ps1' }
    New-Item -ItemType Directory -Force $To | Out-Null
    Copy-Tree $src.FullName $To

    Write-Host '  2/4  The laptop files from github.com/harikrishnan-Design/hk2'
    Invoke-WebRequest -UseBasicParsing -Uri $laptopZip -OutFile (Join-Path $tmp 'laptop.zip')
    Expand-Archive -LiteralPath (Join-Path $tmp 'laptop.zip') -DestinationPath (Join-Path $tmp 'laptop') -Force
    $top = Get-ChildItem -LiteralPath (Join-Path $tmp 'laptop') -Directory | Select-Object -First 1
    $lap = if ($top) { Join-Path $top.FullName 'victory-laptop' } else { '' }
    if (-not $lap -or -not (Test-Path -LiteralPath (Join-Path $lap 'scripts\play-laptop.ps1'))) { throw 'the laptop download has no victory-laptop\scripts\play-laptop.ps1' }
    Get-ChildItem -LiteralPath $lap -Filter '*.cmd' | Copy-Item -Destination $To -Force
    Get-ChildItem -LiteralPath (Join-Path $lap 'scripts') -Filter '*.ps1' | Copy-Item -Destination (Join-Path $To 'scripts') -Force
    Copy-Item -LiteralPath (Join-Path $lap 'README.md') -Destination (Join-Path $To 'LAPTOP-README.md') -Force
    # Downloaded files carry Windows' "from the internet" mark; these are run on purpose.
    Get-ChildItem -LiteralPath $To -Recurse -Include '*.cmd', '*.ps1' | Unblock-File

    Write-Host '  3/4  Shortcuts on the Desktop'
    $desktop = [Environment]::GetFolderPath('Desktop')
    $shell = New-Object -ComObject WScript.Shell
    foreach ($s in @(@('VIctory - Play', 'Play-Laptop.cmd'), @('VIctory - Set page file', 'Set-PageFile.cmd'), @('VIctory - Laptop report', 'Laptop-Report.cmd'))) {
        $link = $shell.CreateShortcut((Join-Path $desktop ($s[0] + '.lnk')))
        $link.TargetPath = Join-Path $To $s[1]
        $link.WorkingDirectory = $To
        $link.Save()
    }
} catch {
    Write-Host ''
    Write-Host "Stopped: $($_.Exception.Message)"
    Write-Host 'Check the internet connection and run it again.'
    exit 1
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host '  4/4  victory.exe: opening its download page in the browser'
Start-Process $releasePage
Write-Host ''
Write-Host "Done. VIctory-NVIDIA is in $To, with three shortcuts on the Desktop:"
Write-Host '  VIctory - Play             starts the game (checks the laptop first)'
Write-Host '  VIctory - Set page file    once, then restart Windows'
Write-Host '  VIctory - Laptop report    a report to paste into the chat'
Write-Host ''
Write-Host 'Still to do by hand:'
Write-Host '  - On the page that opened, under Assets, download victory.exe. Put it in YOUR game folder, next to'
Write-Host "    game_scarlett_master.exe (not in $To)."
Write-Host "  - The step-by-step list is in $To\LAPTOP-README.md"
Write-Host ''
Start-Process explorer.exe $To

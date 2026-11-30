# SPDX-License-Identifier: GPL-3.0-or-later
# Puts victory.exe in your game folder. You pick game_scarlett_master.exe in a normal Windows file window (once:
# it is remembered), and the newest victory.exe from github.com/trustno1-coder/VIctory-NVIDIA's releases is
# downloaded next to it and checked against the SHA-256 GitHub lists for that file. It also remembers both paths
# for Play-Laptop.cmd, so the game's path is not asked for at the first start. Run it again when a new version
# comes out: the older victory.exe is kept as victory-old.exe.
#
# The check proves the file is the one on the release page, unchanged on the way. It does not prove the file is
# safe: it is not signed, and it was not compared with the project's source.
param(
    # game_scarlett_master.exe (or its folder). Not given: the one remembered, else a window to pick it.
    [string]$Exe = '',
    # Show the window to pick the game file even when one is remembered.
    [switch]$Pick
)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$api = 'https://api.github.com/repos/trustno1-coder/VIctory-NVIDIA/releases/latest'
$vhome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
$stateFile = Join-Path $vhome 'rig-launcher.json'

# What play-rig.ps1 remembers (the same file and format it reads and writes).
$state = [pscustomobject]@{}
if (Test-Path -LiteralPath $stateFile) {
    try { $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json } catch { $state = [pscustomobject]@{} }
}
function Set-StateValue($s, [string]$name, $value) {
    if ($s.PSObject.Properties[$name]) { $s.$name = $value } else { $s | Add-Member -NotePropertyName $name -NotePropertyValue $value }
}

Write-Host ''
Write-Host 'victory.exe for your game folder'
Write-Host ''

# ---------------------------------------------------------------------------------------------------------------
# 1. The game file
# ---------------------------------------------------------------------------------------------------------------
if ($Exe -and (Test-Path -LiteralPath $Exe -PathType Container)) { $Exe = Join-Path $Exe 'game_scarlett_master.exe' }
if (-not $Exe -and -not $Pick -and $state.PSObject.Properties['exe'] -and (Test-Path -LiteralPath ([string]$state.exe) -PathType Leaf)) {
    $Exe = [string]$state.exe
    Write-Host "Game file (remembered): $Exe"
    Write-Host '  (another one: run this with -Pick)'
}
if (-not $Exe) {
    Write-Host 'A window opens now: go to your game folder, click game_scarlett_master.exe, then Open.'
    Write-Host '(If you do not see the window, it may be behind this one.)'
    Add-Type -AssemblyName System.Windows.Forms
    $dialog = New-Object System.Windows.Forms.OpenFileDialog
    $dialog.Title = 'Find game_scarlett_master.exe in your game folder'
    $dialog.Filter = 'The game (game_scarlett_master.exe)|game_scarlett_master.exe|All programs (*.exe)|*.exe'
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $answer = $dialog.ShowDialog($owner)
    $owner.Dispose()
    if ($answer -ne [System.Windows.Forms.DialogResult]::OK) { Write-Host 'Nothing picked: nothing changed.'; exit 1 }
    $Exe = $dialog.FileName
}
if (-not (Test-Path -LiteralPath $Exe -PathType Leaf)) { Write-Host "Not found: $Exe. Nothing changed."; exit 1 }
$Exe = (Resolve-Path -LiteralPath $Exe).Path
if ((Split-Path $Exe -Leaf) -ne 'game_scarlett_master.exe') {
    Write-Host "That is $(Split-Path $Exe -Leaf), not game_scarlett_master.exe. Nothing changed: run it again and pick the game's own file."
    exit 1
}
$folder = Split-Path $Exe -Parent
# VIctory-NVIDIA's tools refuse game files inside their own folder (its asset policy, .victory-root).
$up = $folder
while ($up) {
    if (Test-Path -LiteralPath (Join-Path $up '.victory-root')) {
        Write-Host "The game is inside the VIctory-NVIDIA folder ($up), which its tools refuse. Move the game folder out of it,"
        Write-Host 'then run this again. Nothing changed.'
        exit 1
    }
    $parent = Split-Path $up -Parent
    if ($parent -eq $up) { break }
    $up = $parent
}
Write-Host "Game folder: $folder"

# ---------------------------------------------------------------------------------------------------------------
# 2. The newest release's victory.exe, next to it
# ---------------------------------------------------------------------------------------------------------------
Write-Host 'Asking GitHub for the newest VIctory-NVIDIA release ...'
try {
    $release = Invoke-RestMethod -UseBasicParsing -Uri $api
} catch {
    Write-Host "Stopped: GitHub did not answer ($($_.Exception.Message)). Nothing changed: try again in a while."
    exit 1
}
$asset = @($release.assets) | Where-Object { $_.name -eq 'victory.exe' } | Select-Object -First 1
if (-not $asset) { Write-Host "The newest release ($($release.tag_name)) has no victory.exe. Nothing changed."; exit 1 }
$want = $null
if ("$($asset.digest)" -match '^sha256:([0-9a-fA-F]{64})$') { $want = $Matches[1].ToUpper() }
$target = Join-Path $folder 'victory.exe'
if ($want -and (Test-Path -LiteralPath $target) -and (Get-FileHash -LiteralPath $target -Algorithm SHA256).Hash -eq $want) {
    Write-Host "victory.exe $($release.tag_name) is already there: nothing to download."
} else {
    Write-Host ("Downloading victory.exe {0} ({1:N0} MB) ..." -f $release.tag_name, ($asset.size / 1MB))
    $part = "$target.part"
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $part
        $got = (Get-FileHash -LiteralPath $part -Algorithm SHA256).Hash
        if ($want -and $got -ne $want) { throw "its SHA-256 ($got) is not the one GitHub lists ($want)" }
        if (Test-Path -LiteralPath $target) { Move-Item -LiteralPath $target -Destination (Join-Path $folder 'victory-old.exe') -Force }
        Move-Item -LiteralPath $part -Destination $target -Force
    } catch {
        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
        Write-Host "Stopped: $($_.Exception.Message)."
        Write-Host 'Nothing changed. If the game is running, close it first.'
        exit 1
    }
    if ($want) { Write-Host '  checked: it is the file on the release page (its SHA-256 matches the one GitHub lists)' }
    else { Write-Host '  not checked: GitHub lists no SHA-256 for this file' }
}

# ---------------------------------------------------------------------------------------------------------------
# 3. Remembered for Play-Laptop.cmd (play-rig.ps1 reads the same file): the first start does not ask for paths
# ---------------------------------------------------------------------------------------------------------------
New-Item -ItemType Directory -Force $vhome | Out-Null
Set-StateValue $state 'exe' $Exe
Set-StateValue $state 'victory' $target
$state | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $stateFile -Encoding UTF8
Write-Host ''
Write-Host 'Done: victory.exe is next to game_scarlett_master.exe, and both are remembered.'
exit 0

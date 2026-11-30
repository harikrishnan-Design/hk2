# SPDX-License-Identifier: GPL-3.0-or-later
# Read-only. Gathers what is needed to tune VIctory-NVIDIA's laptop launcher to this PC: the laptop model, CPU,
# RAM and its slots, GPUs and screens, Windows' commit and page file, power, disks, and VIctory's own saved
# settings and newest log. Shows the report, saves it to the Desktop and puts it on the clipboard, to paste into
# a chat. Changes nothing.
#
# Privacy: your Windows user name and the PC's name are replaced by <user> and <pc> wherever they appear. No
# serial numbers, accounts, network details or files outside VIctory's own folder are read. It does list the
# programs using the most memory right now, and lines from the game's newest log: read it before you paste it.
param(
    # Where to save the report. Not given: victory-laptop-report.txt on the Desktop.
    [string]$Out = ''
)
$ErrorActionPreference = 'Continue'
$lines = New-Object System.Collections.Generic.List[string]
function Add([string]$text) { $lines.Add($text) }
function Section([string]$name) { $lines.Add(''); $lines.Add("== $name") }
function Failed([string]$what, $err) { $lines.Add(("  ({0} not read: {1})" -f $what, $err.Exception.Message)) }

Add ("VIctory laptop report, {0}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm'))

$cs = $null; $os = $null
try { $cs = Get-CimInstance Win32_ComputerSystem; $os = Get-CimInstance Win32_OperatingSystem } catch { }

# ---------------------------------------------------------------------------------------------------------------
Section 'PC'
try {
    Add ("Model      {0} {1}" -f $cs.Manufacturer, $cs.Model)
    Add ("Windows    {0}, build {1}" -f $os.Caption, $os.BuildNumber)
} catch { Failed 'PC' $_ }

# ---------------------------------------------------------------------------------------------------------------
Section 'CPU'
try {
    foreach ($p in @(Get-CimInstance Win32_Processor)) {
        Add ("{0}: {1} cores, {2} threads, {3} MHz" -f "$($p.Name)".Trim(), $p.NumberOfCores, $p.NumberOfLogicalProcessors, $p.MaxClockSpeed)
    }
} catch { Failed 'CPU' $_ }

# ---------------------------------------------------------------------------------------------------------------
Section 'RAM'
try {
    $sticks = @(Get-CimInstance Win32_PhysicalMemory)
    $installed = [double](($sticks | Measure-Object -Property Capacity -Sum).Sum)
    Add ("Installed  {0:N1} GB in {1} module(s); usable by Windows {2:N1} GB" -f ($installed / 1GB), $sticks.Count, ($cs.TotalPhysicalMemory / 1GB))
    foreach ($s in $sticks) {
        Add ("  {0}: {1:N0} GB, {2} MT/s now ({3} rated), {4}" -f "$($s.DeviceLocator)".Trim(), ($s.Capacity / 1GB), $s.ConfiguredClockSpeed, $s.Speed, "$($s.PartNumber)".Trim())
    }
    $slots = [int](@(Get-CimInstance Win32_PhysicalMemoryArray) | Measure-Object -Property MemoryDevices -Sum).Sum
    if ($slots) { Add ("Slots      {0}, {1} used" -f $slots, $sticks.Count) }
} catch { Failed 'RAM' $_ }

# ---------------------------------------------------------------------------------------------------------------
Section 'Commit and page file'
try {
    Add ("Commit limit {0:N1} GB (RAM + page files), free now {1:N1} GB" -f ([double]$os.TotalVirtualMemorySize * 1KB / 1GB), ([double]$os.FreeVirtualMemory * 1KB / 1GB))
    Add ("Automatically managed page file: {0}" -f [bool]$cs.AutomaticManagedPagefile)
    foreach ($f in @(Get-CimInstance Win32_PageFileSetting)) {
        $size = if ($f.MaximumSize -eq 0) { 'system managed size' } else { '{0} to {1} MB' -f $f.InitialSize, $f.MaximumSize }
        Add ("Setting    {0}, {1}" -f $f.Name, $size)
    }
    foreach ($u in @(Get-CimInstance Win32_PageFileUsage)) {
        Add ("In use     {0}, {1} MB allocated, {2} MB at most so far" -f $u.Name, $u.AllocatedBaseSize, $u.PeakUsage)
    }
} catch { Failed 'page file' $_ }
try {
    $mm = Get-MMAgent -ErrorAction Stop
    Add ("Memory compression: {0}" -f $mm.MemoryCompression)
} catch { Add 'Memory compression: (Windows only tells an administrator)' }
try {
    Add 'Using the most memory now:'
    Get-Process | Group-Object ProcessName | ForEach-Object {
        [pscustomobject]@{ Name = $_.Name; MB = [math]::Round((($_.Group | Measure-Object -Property WorkingSet64 -Sum).Sum) / 1MB) }
    } | Sort-Object MB -Descending | Select-Object -First 10 | ForEach-Object { Add ("  {0,6} MB  {1}" -f $_.MB, $_.Name) }
} catch { Failed 'processes' $_ }

# ---------------------------------------------------------------------------------------------------------------
Section 'GPUs and screens'
try {
    foreach ($v in @(Get-CimInstance Win32_VideoController)) {
        $screen = if ($v.CurrentVerticalResolution) { 'drives a screen at {0}x{1}, {2} Hz' -f $v.CurrentHorizontalResolution, $v.CurrentVerticalResolution, $v.CurrentRefreshRate } else { 'no screen' }
        Add ("{0}, driver {1}, {2}" -f $v.Name, $v.DriverVersion, $screen)
    }
} catch { Failed 'GPUs' $_ }
try {
    # The drivers' own figure of each GPU's dedicated memory (Win32_VideoController stops at 4 GB).
    $class = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    Get-ChildItem $class -ErrorAction SilentlyContinue | ForEach-Object {
        $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        if ($p.DriverDesc -and $p.'HardwareInformation.qwMemorySize') {
            Add ("  {0}: {1:N0} MB dedicated" -f $p.DriverDesc, ([double]$p.'HardwareInformation.qwMemorySize' / 1MB))
        }
    }
} catch { }
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) {
    $q = 'name,memory.total,driver_version,power.limit,power.max_limit,clocks.max.graphics,pcie.link.gen.max,pcie.link.width.max,temperature.gpu,pstate'
    $row = & $smi.Source "--query-gpu=$q" --format=csv,noheader 2>$null | Select-Object -First 1
    Add "nvidia-smi ($q):"
    Add "  $row"
} else {
    Add 'nvidia-smi: not found (the RTX card may be switched off, or its driver is not installed)'
}
try {
    $hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode -ErrorAction Stop).HwSchMode
    Add ("Hardware-accelerated GPU scheduling: {0}" -f $(if ($hags -eq 2) { 'on' } elseif ($hags -eq 1) { 'off' } else { "value $hags" }))
} catch { Add 'Hardware-accelerated GPU scheduling: not set (Windows default)' }

# ---------------------------------------------------------------------------------------------------------------
Section 'Power'
try {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
    $ps = [System.Windows.Forms.SystemInformation]::PowerStatus
    Add ("Power      {0}, battery {1:P0}" -f $ps.PowerLineStatus, $ps.BatteryLifePercent)
} catch { Failed 'power' $_ }
try { Add ("Plan       {0}" -f ("$(powercfg /getactivescheme)".Trim())) } catch { }
try {
    $overlay = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' -ErrorAction Stop).ActiveOverlayAcPowerScheme
    $mode = switch ($overlay) { 'ded574b5-45a0-4f42-8737-46345c09c238' { 'Best performance' } '00000000-0000-0000-0000-000000000000' { 'Balanced' } default { 'other' } }
    Add ("Power mode on the charger: {0} ({1})" -f $mode, $overlay)
} catch { Add 'Power mode on the charger: not set' }

# ---------------------------------------------------------------------------------------------------------------
Section 'Disks'
try {
    foreach ($d in @(Get-PhysicalDisk)) { Add ("{0}: {1} {2}, {3:N0} GB" -f $d.FriendlyName, $d.BusType, $d.MediaType, ($d.Size / 1GB)) }
} catch { Failed 'physical disks' $_ }
try {
    foreach ($l in @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')) { Add ("{0} {1:N0} GB free of {2:N0} GB" -f $l.DeviceID, ($l.FreeSpace / 1GB), ($l.Size / 1GB)) }
} catch { Failed 'drives' $_ }

# ---------------------------------------------------------------------------------------------------------------
Section 'VIctory'
$vhome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
Add ("Folder     {0}{1}" -f $vhome, $(if (Test-Path -LiteralPath $vhome) { '' } else { ' (not there yet: VIctory has not run)' }))
foreach ($name in 'VICTORY_HOME', 'VICTORY_ADAPTER', 'VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR') {
    $v = [Environment]::GetEnvironmentVariable($name)
    if ($v) { Add ("{0}={1}" -f $name, $v) }
}
$state = Join-Path $vhome 'rig-launcher.json'
if (Test-Path -LiteralPath $state) {
    try {
        $j = Get-Content -LiteralPath $state -Raw | ConvertFrom-Json
        foreach ($k in 'exe', 'victory') {
            if ($j.PSObject.Properties[$k]) {
                $path = [string]$j.$k
                $info = if (Test-Path -LiteralPath $path) { $item = Get-Item -LiteralPath $path; ', {0:N1} MB, {1:yyyy-MM-dd}' -f ($item.Length / 1MB), $item.LastWriteTime } else { ' (not there now)' }
                Add ("{0,-10} {1}{2}" -f $k, $path, $info)
            }
        }
    } catch { Failed 'rig-launcher.json' $_ }
}
$menu = Join-Path $vhome 'victory-settings.txt'
if (Test-Path -LiteralPath $menu) {
    Add 'Saved settings (victory-settings.txt):'
    Get-Content -LiteralPath $menu | Where-Object { $_ -match '^\s*VICTORY_' } | ForEach-Object { Add "  $_" }
}
$crashes = Join-Path $vhome 'data\7952987A\crashes.log'
if (Test-Path -LiteralPath $crashes) {
    Add 'crashes.log, last 12 lines:'
    Get-Content -LiteralPath $crashes -Tail 12 | ForEach-Object { Add ("  " + ($_.Substring(0, [math]::Min(300, $_.Length)))) }
}
$logs = Join-Path $vhome 'logs'
$newest = Get-ChildItem -LiteralPath $logs -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($newest) {
    Add ("Newest log {0}, {1:N0} KB, {2:yyyy-MM-dd HH:mm}; its key lines (at most 80):" -f $newest.Name, ($newest.Length / 1KB), $newest.LastWriteTime)
    $pattern = 'host device|adapter|console|switches|FRAME GEN|frame times|pipeline workers|pressure|out of memory|0x8007000E|0x887A|E_OUTOFMEMORY|left to commit|commit|device removed|DXGI_ERROR|budget|panic|crash|error|fatal'
    $hits = @(Select-String -LiteralPath $newest.FullName -Pattern $pattern -ErrorAction SilentlyContinue)
    $keep = if ($hits.Count -gt 80) { @($hits[0..39]) + @($hits[($hits.Count - 40)..($hits.Count - 1)]) } else { $hits }
    if ($hits.Count -gt 80) { Add ("  ({0} matching lines: the first 40 and the last 40)" -f $hits.Count) }
    foreach ($h in $keep) { Add ("  " + ($h.Line.Substring(0, [math]::Min(300, $h.Line.Length)))) }
} else {
    Add 'No VIctory log yet.'
}

# ---------------------------------------------------------------------------------------------------------------
# Out: the user name and the PC's name taken out, then shown, saved and put on the clipboard.
$text = $lines -join "`r`n"
foreach ($pair in @(@($env:USERPROFILE, '<user>'), @($env:USERNAME, '<user>'), @($env:COMPUTERNAME, '<pc>'))) {
    if ($pair[0] -and $pair[0].Length -ge 3) { $text = [regex]::Replace($text, [regex]::Escape($pair[0]), $pair[1], 'IgnoreCase') }
}
Write-Host $text
if (-not $Out) {
    $desktop = [Environment]::GetFolderPath('Desktop')
    if (-not $desktop) { $desktop = $PSScriptRoot }
    $Out = Join-Path $desktop 'victory-laptop-report.txt'
}
try {
    [IO.File]::WriteAllText($Out, $text, (New-Object System.Text.UTF8Encoding $false))
    Write-Host ''
    Write-Host "Saved to $Out"
} catch { Write-Host "Not saved: $($_.Exception.Message)" }
try {
    Set-Clipboard -Value $text -ErrorAction Stop
    Write-Host 'Also on the clipboard: read it, then paste it into the chat.'
} catch { Write-Host 'Not put on the clipboard: open the saved file and copy it from there.' }

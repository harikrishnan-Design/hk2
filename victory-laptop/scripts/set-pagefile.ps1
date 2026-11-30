# SPDX-License-Identifier: GPL-3.0-or-later
# Sets a fixed-size Windows page file big enough for VIctory-NVIDIA on a PC with little RAM (16 GB), and turns
# Windows' memory compression back on if it is off. Needs administrator rights (it asks for them) and a restart
# of Windows afterwards. Set-PageFile.cmd runs this.
#
# Why: victory.exe wants RAM and page file together to reach 52 GB of commit (play.rs, MEMORY_NEEDED_GB). The
# project's test PC commits about 48 GB in all while the game runs, and past Windows' limit allocations fail
# and the game stops ("Failed to allocate", or it closes while loading a scene). On 16 GB of RAM that means a
# page file of 36 GB or more. This sets RAM + page file to about 56 GB (about 40 GB of page file on 16 GB of
# RAM), with initial = maximum, so the file never has to grow in the middle of a load.
#
#   Set-PageFile.cmd                  set it, on the Windows drive (asks first)
#   Set-PageFile.cmd -SizeMB 49152    another size
#   Set-PageFile.cmd -Check           only show what is set now
#   Set-PageFile.cmd -Undo            back to "Automatically manage paging file size for all drives"
param(
    [ValidateRange(0, 262144)][int]$SizeMB = 0,
    [switch]$Check,
    [switch]$Undo,
    # Take the default answer to every question.
    [switch]$Yes,
    # (Given to the copy started with administrator rights.)
    [switch]$Elevated
)
$ErrorActionPreference = 'Continue'
$interactive = [Environment]::UserInteractive -and -not [Console]::IsInputRedirected -and -not $Yes

function Write-Line([string]$tag, [string]$text) {
    $color = switch ($tag) { 'OK' { 'Green' } 'WARN' { 'Yellow' } 'FIX' { 'Red' } default { 'Gray' } }
    Write-Host ('  [{0,-4}] ' -f $tag) -ForegroundColor $color -NoNewline
    Write-Host $text
}

function Read-YesNo([string]$question, [bool]$default) {
    if (-not $interactive) { return $default }
    $hint = if ($default) { '[Y/n]' } else { '[y/N]' }
    $prompt = "$question $hint"
    $answer = ([string](Read-Host $prompt)).Trim()
    if (-not $answer) { return $default }
    return ($answer -match '^(y|yes)$')
}

function Stop-Here([int]$code) {
    if ($Elevated) { Write-Host ''; Read-Host 'Press Enter to close this window' | Out-Null }
    exit $code
}

# RAM and page file together that this aims for: victory.exe's 52 GB and some room for Windows.
$TargetCommitGB = 56
$NeededCommitGB = 52

$cs = Get-CimInstance Win32_ComputerSystem
$os = Get-CimInstance Win32_OperatingSystem
$visibleGB = $cs.TotalPhysicalMemory / 1GB
$limitGB = [double]$os.TotalVirtualMemorySize * 1KB / 1GB
$drive = $env:SystemDrive
if (-not $drive) { $drive = 'C:' }
$name = "$drive\pagefile.sys"
if ($SizeMB -eq 0) {
    $SizeMB = [int]([math]::Max(8, [math]::Ceiling($TargetCommitGB - $visibleGB)) * 1024)
}

# ---------------------------------------------------------------------------------------------------------------
# What is set now
# ---------------------------------------------------------------------------------------------------------------
Write-Host ''
Write-Host 'Windows page file for VIctory-NVIDIA'
Write-Host ''
Write-Line 'INFO' ("RAM {0:N1} GB; commit limit now {1:N1} GB (RAM + page files); the game wants {2} GB" -f $visibleGB, $limitGB, $NeededCommitGB)
$auto = [bool]$cs.AutomaticManagedPagefile
$settings = @(Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue)
$usage = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
if ($auto) {
    Write-Line 'INFO' 'Page file: "Automatically manage paging file size for all drives" is on'
} elseif (-not $settings.Count) {
    Write-Line 'WARN' 'Page file: none set'
}
foreach ($s in $settings) {
    $size = if ($s.MaximumSize -eq 0) { 'system managed size' } else { '{0:N0} to {1:N0} MB' -f $s.InitialSize, $s.MaximumSize }
    Write-Line 'INFO' ("Page file setting: {0}, {1}" -f $s.Name, $size)
}
foreach ($u in $usage) {
    Write-Line 'INFO' ("Page file in use now: {0}, {1:N0} MB" -f $u.Name, $u.AllocatedBaseSize)
}
$compression = $null
try { $compression = [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression } catch { $compression = $null }
if ($compression -eq $true) { Write-Line 'OK' 'Memory compression is on' }
elseif ($compression -eq $false) { Write-Line 'WARN' 'Memory compression is off' }

if ($Check) { Stop-Here 0 }

# ---------------------------------------------------------------------------------------------------------------
# What will change, and room for it
# ---------------------------------------------------------------------------------------------------------------
Write-Host ''
if ($Undo) {
    Write-Line 'INFO' 'Change: back to "Automatically manage paging file size for all drives".'
} else {
    $disk = Get-CimInstance Win32_LogicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceID -ieq $drive } | Select-Object -First 1
    $freeMB = if ($disk) { [double]$disk.FreeSpace / 1MB } else { 0 }
    # The space the page file there holds now is used again.
    $heldMB = [double]((@($usage | Where-Object { $_.Name -ieq $name }) | Measure-Object -Property AllocatedBaseSize -Sum).Sum)
    $roomMB = $freeMB + $heldMB
    Write-Line 'INFO' ("Change: {0} fixed at {1:N0} MB (initial = maximum), so RAM + page file reach about {2:N0} GB" -f $name, $SizeMB, ($visibleGB + $SizeMB / 1024))
    if ($auto) { Write-Line 'INFO' 'Automatic management is turned off for it (the setting is then the one above).' }
    Write-Line 'INFO' ("{0} has {1:N0} GB free (with the page file's own {2:N0} GB)" -f $drive, ($roomMB / 1024), ($heldMB / 1024))
    if ($roomMB -lt $SizeMB + 10240) {
        Write-Line 'FIX' ("Not enough room on {0}: the page file needs {1:N0} GB and 10 GB should stay free. Free some space," -f $drive, ($SizeMB / 1024))
        Write-Host  '         or give a smaller size with -SizeMB (36864 at least on 16 GB of RAM). Nothing changed.'
        Stop-Here 2
    }
    if (($visibleGB + $SizeMB / 1024) -lt $NeededCommitGB) {
        Write-Line 'WARN' ("With {0:N0} MB, RAM + page file stay under the {1} GB the game wants." -f $SizeMB, $NeededCommitGB)
    }
}
if ($compression -eq $false) { Write-Line 'INFO' 'Change: memory compression turned back on.' }

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $Elevated) {
    Write-Host ''
    if (-not (Read-YesNo 'Make this change? (administrator rights are asked for next; Windows needs a restart after)' $true)) {
        Write-Host 'Nothing changed.'
        Stop-Here 1
    }
}
if (-not $admin) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Elevated', '-Yes', '-SizeMB', [string]$SizeMB)
    if ($Undo) { $argList += '-Undo' }
    try {
        $p = Start-Process powershell -Verb RunAs -ArgumentList $argList -Wait -PassThru -ErrorAction Stop
        exit $p.ExitCode
    } catch {
        Write-Host 'Administrator rights were not given: nothing changed.'
        exit 1
    }
}

# ---------------------------------------------------------------------------------------------------------------
# The change (administrator)
# ---------------------------------------------------------------------------------------------------------------
Write-Host ''
if ($Undo) {
    try {
        Set-CimInstance -InputObject (Get-CimInstance Win32_ComputerSystem) -Property @{ AutomaticManagedPagefile = $true } -ErrorAction Stop
        Write-Line 'OK' 'Windows manages the page file again. Restart Windows for it to take effect.'
        Stop-Here 0
    } catch {
        Write-Line 'FIX' "Failed: $($_.Exception.Message). Open sysdm.cpl > Advanced > Performance > Settings > Advanced > Virtual memory."
        Stop-Here 1
    }
}

$wasAuto = [bool](Get-CimInstance Win32_ComputerSystem).AutomaticManagedPagefile
$done = $false
try {
    if ($wasAuto) {
        Set-CimInstance -InputObject (Get-CimInstance Win32_ComputerSystem) -Property @{ AutomaticManagedPagefile = $false } -ErrorAction Stop
    }
    $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Where-Object { $_.Name -ieq $name } | Select-Object -First 1
    if (-not $pf) {
        $pf = New-CimInstance -ClassName Win32_PageFileSetting -Property @{ Name = $name; InitialSize = [uint32]$SizeMB; MaximumSize = [uint32]$SizeMB } -ErrorAction Stop
        $pf = Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Where-Object { $_.Name -ieq $name } | Select-Object -First 1
    }
    if (-not $pf) { throw "no page file setting for $name could be made" }
    if ($pf.InitialSize -ne $SizeMB -or $pf.MaximumSize -ne $SizeMB) {
        Set-CimInstance -InputObject $pf -Property @{ InitialSize = [uint32]$SizeMB; MaximumSize = [uint32]$SizeMB } -ErrorAction Stop
    }
    # Read back: only a setting Windows shows is taken as done.
    $back = Get-CimInstance Win32_PageFileSetting -ErrorAction Stop | Where-Object { $_.Name -ieq $name } | Select-Object -First 1
    if (-not $back -or $back.InitialSize -ne $SizeMB -or $back.MaximumSize -ne $SizeMB) { throw 'the page file setting did not read back as set' }
    $done = $true
} catch {
    Write-Line 'FIX' "Failed: $($_.Exception.Message)"
}
if (-not $done) {
    # Never leave Windows with automatic management off and no page file set.
    if ($wasAuto) {
        try {
            Set-CimInstance -InputObject (Get-CimInstance Win32_ComputerSystem) -Property @{ AutomaticManagedPagefile = $true } -ErrorAction Stop
            Write-Line 'OK' 'Put back as it was: Windows manages the page file.'
        } catch {
            Write-Line 'FIX' 'Could not put automatic management back. Open sysdm.cpl > Advanced > Performance > Settings > Advanced >'
            Write-Host  '         Virtual memory, and tick "Automatically manage paging file size for all drives".'
        }
    }
    Write-Host  '         To set it by hand: sysdm.cpl > Advanced > Performance > Settings > Advanced > Virtual memory > Change,'
    Write-Host  ("         untick Automatically manage, pick {0}, Custom size {1} and {1}, Set, OK." -f $drive, $SizeMB)
    Stop-Here 1
}
Write-Line 'OK' ("{0} set to {1:N0} MB" -f $name, $SizeMB)

if ($compression -eq $false) {
    try {
        Enable-MMAgent -MemoryCompression -ErrorAction Stop
        Write-Line 'OK' 'Memory compression turned on'
    } catch {
        Write-Line 'WARN' "Memory compression not turned on: $($_.Exception.Message)"
    }
}

Write-Host ''
Write-Line 'FIX' 'Restart Windows now: the new page file takes effect at the next start.'
Write-Host  '         Then run Play-Laptop.cmd -Check: the commit line should say OK.'
Stop-Here 0

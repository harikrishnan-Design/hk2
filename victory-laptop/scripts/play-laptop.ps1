# SPDX-License-Identifier: GPL-3.0-or-later
# Laptop launcher for VIctory-NVIDIA, set up for a GeForce RTX 4060 Laptop GPU (8 GB of VRAM).
#
# Put this file in the scripts folder of a VIctory-NVIDIA checkout (beside play-rig.ps1) and Play-Laptop.cmd
# in the folder above it. It checks what is different on a gaming laptop, then hands over to
# scripts\play-rig.ps1 (the project's own launcher: memory checks, shader preload, run summaries) with
# settings that fit an 8 GB laptop card. Nothing in the layer or in the title's files is changed.
#
# The settings, and why:
#   - Series S profile (a 1280x720 scene, upscaled by DLSS). Series X at 1440p needs about 8 GB of VRAM by
#     itself; the Series S render targets peak near 0.4 GB (measured on an RTX 4060 Laptop, resource.rs).
#   - DLSS Quality (the 720p scene) by default; -Dlss balanced (626p) or performance (540p) for less GPU work.
#   - DLSS frame generation 2x on an RTX 40 card, asked for explicitly: play-rig.ps1 would leave it out where
#     the GPU-scheduling registry value is missing, while the layer asks the driver itself and says at the
#     start if scheduling is off. -NoFrameGen turns it off.
#   - VICTORY_ADAPTER set to the RTX card's model number. The layer's own pick skips an integrated GPU only
#     when it reports less than 2 GB of its own memory, and the Radeon graphics in many AMD laptop CPUs
#     report 2 GB or more with the screen attached: the game would then start on the integrated GPU.
#   - With less than 24 GB of RAM (a 16 GB laptop):
#       VICTORY_PIPELINE_WORKERS=2: the game builds 2 pipelines at a time (the layer's own choice is up to 8);
#       VICTORY_PRELOAD_JOBS=3 (at most): the shader preload runs 3 driver-compiler processes at once, not
#       two thirds of the CPU's threads (about 10 on a 16-thread laptop CPU), each of which can take
#       gigabytes. Both trade time for memory. The layer's own caches already shrink by themselves under
#       24 GB (residency::small_host_ram, issue #1520): nothing is set for those.
#   - VICTORY_RESIDENCY_PRIORITY stays off: on an RTX 4060 Laptop with 16 GB of RAM a tester lost the
#     device with it on (host.rs).
#
# Checked first: the RTX card is switched on (not an Eco / integrated-only GPU mode), the charger, Windows'
# power mode, whether the screen is wired to the RTX card or to the integrated GPU, Windows' graphics
# preference for victory.exe, and choices saved in the F1 menu (a saved one wins over the launcher). On the
# memory side: RAM held back for the integrated GPU, Windows' memory compression, and whether RAM and page file
# reach the 52 GB of commit victory.exe asks for (play.rs, MEMORY_NEEDED_GB). Short of that it does not start
# (unless told to): Set-PageFile.cmd sets a page file that reaches it.
#
#   .\Play-Laptop.cmd                         check, then play
#   .\Play-Laptop.cmd -Check                  the checks and the command only; nothing started or changed
#   .\Play-Laptop.cmd -Dlss performance       a smaller scene if the GPU is the limit (F3: GPU near 100 %)
#   .\Play-Laptop.cmd -NoFrameGen             no frame generation (less input lag)
#   .\Play-Laptop.cmd -FixGpuPreference       also set Windows' graphics preference for victory.exe to the RTX
#   .\Play-Laptop.cmd -Watch                  a second window: fps, VRAM, temperature every minute
#   .\Play-Laptop.cmd -Set VICTORY_X=1        add or override any switch (passed on to play-rig.ps1)
param(
    # The title's game_scarlett_master.exe (or its folder). Not given: what play-rig.ps1 remembers, else asked.
    [string]$Exe,
    # victory.exe. Not given: what play-rig.ps1 remembers, the one beside the title, else target\release.
    [string]$Victory,
    [ValidateSet('quality', 'balanced', 'performance')][string]$Dlss = 'quality',
    [switch]$NoFrameGen,
    # Frames a second at most (0: no cap).
    [ValidateRange(0, 1000)][int]$Fps = 0,
    [ValidateSet('auto', 'yes', 'no')][string]$Preload = 'auto',
    # Set Windows' graphics preference (Settings > System > Display > Graphics) for victory.exe to High
    # performance. Per user, undone in that same Settings page.
    [switch]$FixGpuPreference,
    [switch]$Check,
    [switch]$Watch,
    [string[]]$Set = @(),
    # Take the default answer to every question.
    [switch]$Yes
)
$ErrorActionPreference = 'Continue'
$rigScript = Join-Path $PSScriptRoot 'play-rig.ps1'
if (-not (Test-Path -LiteralPath $rigScript)) {
    Write-Host "Not found: $rigScript"
    Write-Host 'Put play-laptop.ps1 in the scripts folder of your VIctory-NVIDIA checkout, beside play-rig.ps1.'
    exit 2
}
$repo = Split-Path $PSScriptRoot -Parent
$vhome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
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

Write-Host ''
Write-Host 'VIctory-NVIDIA laptop check (set up for an RTX 4060 Laptop GPU, 8 GB)'
Write-Host ''

# ---------------------------------------------------------------------------------------------------------------
# The RTX card: switched on, its name and memory
# ---------------------------------------------------------------------------------------------------------------
$card = $null
$smi = Get-Command nvidia-smi -ErrorAction SilentlyContinue
if ($smi) {
    $row = & $smi.Source --query-gpu=name,memory.total,driver_version --format=csv,noheader,nounits 2>$null | Select-Object -First 1
    if ($row -match '^\s*(.+?),\s*(\d+),\s*([\d.]+)\s*$') {
        $card = [pscustomobject]@{ Name = $Matches[1]; VramMB = [int]$Matches[2]; Driver = $Matches[3] }
    }
}
$controllers = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue)
$nvidiaController = $controllers | Where-Object { $_.Name -match 'NVIDIA' } | Select-Object -First 1
if (-not $card -and $nvidiaController) {
    $card = [pscustomobject]@{ Name = $nvidiaController.Name; VramMB = 0; Driver = $nvidiaController.DriverVersion }
}
if (-not $card) {
    Write-Line 'FIX' "No NVIDIA card found. Many laptops can switch the RTX card off: Eco mode, an 'Integrated' or"
    Write-Host  "         'iGPU only' GPU mode in the maker's app, or the discrete GPU disabled in the BIOS. Switch it to"
    Write-Host  "         Hybrid / Standard / Optimus or to dGPU mode, restart, and run this again."
    exit 2
}
$vram = if ($card.VramMB) { '{0:N1} GB' -f ($card.VramMB / 1024) } else { 'memory unknown' }
Write-Line 'OK' ("{0}, {1}, driver {2}" -f $card.Name, $vram, $card.Driver)
$generation = if ($card.Name -match 'RTX\W*(\d{2})\d{2}') { [int]$Matches[1] } else { 0 }
if ($card.Name -notmatch 'Laptop') {
    Write-Line 'INFO' 'Not a laptop GPU by its name: going on with the laptop settings anyway (play-rig.ps1 alone picks for desktops).'
}
if ($generation -gt 0 -and $generation -lt 40) {
    Write-Line 'INFO' "RTX $generation : DLSS works, DLSS frame generation does not (NVIDIA's is RTX 40 and later); see the README for FSR 3."
}
if ($card.VramMB -gt 9216) {
    Write-Line 'INFO' ("{0} of VRAM: more than this launcher is set up for. It keeps the Series S profile; play-rig.ps1 alone tries Series X." -f $vram)
}

# ---------------------------------------------------------------------------------------------------------------
# Keep the game on the RTX card
# ---------------------------------------------------------------------------------------------------------------
$integrated = @($controllers | Where-Object { $_.Name -and $_.Name -notmatch 'NVIDIA|Microsoft (Basic|Remote)|Virtual|Parsec|Meta' })
if ($env:VICTORY_ADAPTER) {
    Write-Line 'OK' "VICTORY_ADAPTER is already set to '$($env:VICTORY_ADAPTER)': kept"
} else {
    # The model number alone: DXGI's name for the card can differ from nvidia-smi's in its spaces.
    $model = if ($card.Name -match '(\d{4})') { $Matches[1] } else { 'NVIDIA' }
    $env:VICTORY_ADAPTER = $model
    Write-Line 'OK' "VICTORY_ADAPTER=$model : the game's device is made on the RTX card, never on the integrated GPU"
}
foreach ($i in $integrated) {
    $amd = if ($i.Name -match 'Radeon' -and $i.Name -notmatch 'RX\s*\d') { ' (AMD integrated graphics often report 2 GB or more, which the layer''s own pick would take)' } else { '' }
    Write-Line 'INFO' ("Integrated GPU: {0}{1}" -f $i.Name, $amd)
}

# Which GPU each screen is wired to. The Series S picture is 1920x1080 (run.rs: "a 1920x1080 output").
$maker = "$((Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).Manufacturer)"
$asus = $maker -match 'ASUS'
$screens = @($controllers | Where-Object { $_.CurrentVerticalResolution })
foreach ($v in $screens) {
    $w = [int]$v.CurrentHorizontalResolution; $h = [int]$v.CurrentVerticalResolution
    $how = if ($v.Name -match 'NVIDIA') { 'on the RTX card (no copy)' } else { "on $($v.Name) (hybrid: each frame copied to it)" }
    $fit = ''
    if ($w -eq 1920 -and $h -eq 1080) { $fit = '; the Series S picture''s own size' }
    elseif ($w * 9 -ne $h * 16) { $fit = '; not 16:9, so the 1920x1080 picture does not fill it exactly' }
    Write-Line 'INFO' ("Screen {0}x{1} at {2} Hz, {3}{4}" -f $w, $h, $v.CurrentRefreshRate, $how, $fit)
}
$onCard = @($screens | Where-Object { $_.Name -match 'NVIDIA' }).Count -gt 0
$onIntegrated = @($screens | Where-Object { $_.Name -notmatch 'NVIDIA' }).Count -gt 0
if ($onIntegrated) {
    if ($asus) {
        Write-Line 'INFO' 'ASUS: Armoury Crate > GPU Mode > Ultimate puts the built-in screen on the RTX card (the MUX switch;'
        Write-Host  '         it asks to restart). Standard (hybrid) works too, a little slower. Never Eco: it switches the RTX card off.'
    } else {
        Write-Line 'INFO' 'Hybrid (Optimus): frames for that screen are copied to the integrated GPU. That works, frame generation'
        Write-Host  "         included. A MUX switch (a dGPU / Discrete / Ultimate GPU mode in the maker's app) skips the copy; it"
        Write-Host  '         takes a restart.'
    }
}
if ($onCard -and $onIntegrated) {
    Write-Line 'INFO' 'Two screens: the game opens on the main display. To choose: Settings > System > Display, pick the screen,'
    Write-Host  '         "Make this my main display". A screen on the RTX card avoids the copy.'
}

# Windows' graphics preference for victory.exe (found as play-rig.ps1 finds it).
$state = $null
$stateFile = Join-Path $vhome 'rig-launcher.json'
if (Test-Path -LiteralPath $stateFile) { try { $state = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json } catch { $state = $null } }
$gameGuess = ''
if ($Exe) { $gameGuess = $Exe } elseif ($state -and $state.PSObject.Properties['exe']) { $gameGuess = $state.exe }
$candidates = @()
if ($Victory) { $candidates += $Victory }
if ($state -and $state.PSObject.Properties['victory']) { $candidates += $state.victory }
if ($gameGuess) {
    if (Test-Path -LiteralPath $gameGuess -PathType Container) { $candidates += (Join-Path $gameGuess 'victory.exe') }
    else { $candidates += (Join-Path (Split-Path $gameGuess -Parent) 'victory.exe') }
}
$candidates += (Join-Path $repo 'target\release\victory.exe')
$runner = $null
foreach ($c in $candidates) {
    if ($c -and (Test-Path -LiteralPath $c -PathType Leaf)) { $runner = (Resolve-Path -LiteralPath $c).Path; break }
}
$prefPath = 'Software\Microsoft\DirectX\UserGpuPreferences'
if ($runner) {
    $pref = $null
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($prefPath)
    if ($key) { $pref = $key.GetValue($runner); $key.Close() }
    if ("$pref" -match 'GpuPreference=2;') {
        Write-Line 'OK' 'Windows graphics preference for victory.exe: High performance'
    } elseif ($FixGpuPreference -and -not $Check) {
        # Keep any other flags Windows keeps in the same value; only GpuPreference changes.
        $value = (("$pref" -replace 'GpuPreference=\d;', '') + 'GpuPreference=2;')
        $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($prefPath)
        $key.SetValue($runner, $value, [Microsoft.Win32.RegistryValueKind]::String)
        $key.Close()
        Write-Line 'OK' "Windows graphics preference for $runner set to High performance"
        Write-Host  '         (Settings > System > Display > Graphics shows it and takes it back)'
    } else {
        Write-Line 'INFO' "Windows graphics preference for victory.exe is not High performance. VICTORY_ADAPTER already puts the"
        Write-Host  '         game on the RTX card; -FixGpuPreference sets the preference as well.'
    }
} else {
    Write-Line 'INFO' 'victory.exe not found yet: play-rig.ps1 below looks for it (or give -Victory).'
}

# ---------------------------------------------------------------------------------------------------------------
# Power
# ---------------------------------------------------------------------------------------------------------------
$onBattery = $false
try {
    Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
    $onBattery = [System.Windows.Forms.SystemInformation]::PowerStatus.PowerLineStatus -eq [System.Windows.Forms.PowerLineStatus]::Offline
} catch {
    # Win32_Battery: 1 is discharging.
    $onBattery = @(Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Where-Object { $_.BatteryStatus -eq 1 }).Count -gt 0
}
if ($onBattery) {
    Write-Line 'FIX' 'On battery: plug in the charger. On battery the RTX card gets a fraction of its power and Windows slows'
    Write-Host  '         the CPU, and the CPU is what this layer needs most.'
} else {
    Write-Line 'OK' 'On the charger'
}
$overlay = $null
try { $overlay = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes' -ErrorAction Stop).ActiveOverlayAcPowerScheme } catch { $overlay = $null }
if ($overlay -eq 'ded574b5-45a0-4f42-8737-46345c09c238') {
    Write-Line 'OK' 'Windows power mode on the charger: Best performance'
} else {
    Write-Line 'INFO' 'Windows power mode is not Best performance (Settings > System > Power & battery > Power mode).'
}
if ($asus) {
    Write-Line 'INFO' 'ASUS: Armoury Crate > Operating Mode > Turbo (on the charger), or Performance: it sets the power the RTX'
    Write-Host  '         card and the CPU may draw.'
} else {
    Write-Line 'INFO' "Put the laptop maker's own app (Armoury Crate, Legion Space / Vantage, OMEN Gaming Hub, MSI Center ...) in its"
    Write-Host  '         Performance or Turbo mode: it sets the power the RTX card and the CPU may draw.'
}

# ---------------------------------------------------------------------------------------------------------------
# GPU scheduling, which DLSS frame generation needs
# ---------------------------------------------------------------------------------------------------------------
# play-rig.ps1 reads a missing HwSchMode as off and then leaves frame generation out. The layer asks the driver
# itself (Streamline) and its start notice says "DLSS FRAME GEN: WINDOWS GPU SCHEDULING (HAGS) IS OFF" when it
# is, so on an RTX 40 card frame generation is asked for explicitly here.
$askFrameGen = (-not $NoFrameGen) -and $generation -ge 40
if ($generation -ge 40) {
    $hags = $null
    try { $hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -Name HwSchMode -ErrorAction Stop).HwSchMode } catch { $hags = $null }
    if ($hags -eq 2) {
        Write-Line 'OK' 'Hardware-accelerated GPU scheduling is on (DLSS frame generation needs it)'
    } elseif ($hags -eq 1) {
        Write-Line 'FIX' 'Hardware-accelerated GPU scheduling is off, and DLSS frame generation needs it: Settings > System >'
        Write-Host  '         Display > Graphics > (Advanced / Change default) graphics settings, turn it on, restart Windows.'
    } else {
        Write-Line 'WARN' 'Hardware-accelerated GPU scheduling is not set in the registry, and play-rig.ps1 reads that as off. Frame'
        Write-Host  '         generation is asked for anyway; if scheduling really is off, the start notice says "HAGS IS OFF".'
        Write-Host  '         To be sure: Settings > System > Display > Graphics > (Advanced / Change default) graphics settings,'
        Write-Host  '         switch it on (if it already shows On, off and on again), then restart Windows.'
    }
}

# ---------------------------------------------------------------------------------------------------------------
# RAM, and the memory Windows can promise (commit)
# ---------------------------------------------------------------------------------------------------------------
# victory.exe's own check (play.rs, MEMORY_NEEDED_GB): RAM and page file together should reach 52 GB. The
# project's test PC commits about 48 GB in all while the game runs; past Windows' limit allocations fail and
# the game stops ("Failed to allocate", or it closes while loading a scene).
$NeededCommitGB = 52
$switches = [ordered]@{}
$cs = Get-CimInstance Win32_ComputerSystem
$os = Get-CimInstance Win32_OperatingSystem
$visibleGB = $cs.TotalPhysicalMemory / 1GB
$installedGB = [double]((@(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue) | Measure-Object -Property Capacity -Sum).Sum) / 1GB
$ramGB = [math]::Round($visibleGB)
$small = $visibleGB -lt 24

if ($small) {
    Write-Line 'WARN' ("{0} GB of RAM: under the 32 GB the project asks for. It runs with the settings below and leans on the" -f $ramGB)
    Write-Host  '         page file, so expect some stutter while Windows pages. Close the browser, Discord and other programs first.'
    # The upgrade path: a free slot, or modules to replace.
    $modules = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction SilentlyContinue).Count
    $slots = [int]((@(Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction SilentlyContinue) | Measure-Object -Property MemoryDevices -Sum).Sum)
    if ($modules -gt 0 -and $slots -gt 0) {
        if ($modules -ge $slots) {
            Write-Line 'INFO' ("All {0} RAM slots are used ({0} x {1:N0} GB): 32 GB means {0} modules of {2:N0} GB in their place." -f $slots, ($installedGB / $modules), (32 / $slots))
        } else {
            Write-Line 'INFO' ("{0} of {1} RAM slots used: a module added in a free slot raises the RAM." -f $modules, $slots)
        }
    }
} else {
    Write-Line 'OK' "$ramGB GB of RAM"
}

# RAM the BIOS keeps for the integrated GPU is gone before Windows starts.
if ($installedGB -gt 0 -and ($installedGB - $visibleGB) -ge 1.5) {
    Write-Line 'WARN' ("{0:N0} GB installed, {1:N1} GB usable: {2:N1} GB is held back, most likely for the integrated GPU" -f $installedGB, $visibleGB, ($installedGB - $visibleGB))
    Write-Host  "         ('UMA frame buffer size' or 'iGPU memory' in the BIOS). The RTX card draws the game, so if the BIOS"
    Write-Host  '         offers it, set that to its smallest (512 MB or Auto): the memory comes back to Windows.'
}

# Commit: RAM plus page files, as Windows has them set.
$limitGB = [double]$os.TotalVirtualMemorySize * 1KB / 1GB
$pageFiles = @(Get-CimInstance Win32_PageFileSetting -ErrorAction SilentlyContinue)
$systemSized = [bool]$cs.AutomaticManagedPagefile -or @($pageFiles | Where-Object { $_.MaximumSize -eq 0 }).Count -gt 0
$fileMaxGB = [double]((@($pageFiles) | Measure-Object -Property MaximumSize -Sum).Sum) / 1024
# A system-managed page file can grow to about three times the RAM (4 GB at least).
$reachGB = if ($systemSized) { [math]::Max($limitGB, $visibleGB + [math]::Max(3 * $visibleGB, 4)) } else { $visibleGB + $fileMaxGB }
$commitShort = $false
if ($reachGB -ge $NeededCommitGB) {
    if ($systemSized) {
        Write-Line 'OK' ("Page file system managed: Windows can grow it to about {0:N0} GB of commit; the game wants {1} GB" -f $reachGB, $NeededCommitGB)
        if ($small) {
            Write-Line 'INFO' 'A system-managed page file grows while the game loads. If loads still fail, Set-PageFile.cmd sets a'
            Write-Host  '         fixed one that never has to grow.'
        }
    } else {
        Write-Line 'OK' ("RAM and page file reach {0:N0} GB of commit; the game wants {1} GB" -f $reachGB, $NeededCommitGB)
    }
} else {
    $what = if ($pageFiles.Count) { 'a page file of {0:N0} GB at most' -f $fileMaxGB } else { 'no page file' }
    Write-Line 'FIX' ("RAM and page file reach {0:N0} GB of commit ({1:N0} GB of RAM, {2}); the game wants {3} GB." -f $reachGB, $visibleGB, $what, $NeededCommitGB)
    Write-Host  '         Run Set-PageFile.cmd once (it asks for administrator rights and sets a fixed page file big enough),'
    Write-Host  '         then restart Windows.'
    $commitShort = $true
}

# Memory compression keeps more of the game in RAM instead of the page file. On by default in Windows.
if ($small) {
    try {
        $mm = Get-MMAgent -ErrorAction Stop
        if ($mm.MemoryCompression) { Write-Line 'OK' 'Windows memory compression is on' }
        else { Write-Line 'FIX' 'Windows memory compression is off: Set-PageFile.cmd turns it back on (Windows has it on by default).' }
    } catch { }
}

if ($small) {
    $switches['VICTORY_PIPELINE_WORKERS'] = '2'
    Write-Line 'OK' 'VICTORY_PIPELINE_WORKERS=2 : the game builds 2 pipelines at a time (the layer''s own choice: up to 8)'
    $preloadDefault = [math]::Max(1, [math]::Floor([Environment]::ProcessorCount * 2 / 3))
    $preloadJobs = [math]::Min(3, $preloadDefault)
    $switches['VICTORY_PRELOAD_JOBS'] = [string]$preloadJobs
    Write-Line 'OK' ("VICTORY_PRELOAD_JOBS={0} : the shader preload runs {0} compiler processes at once, not {1}; slower, but each can take gigabytes" -f $preloadJobs, $preloadDefault)
    Write-Line 'INFO' 'The layer''s own caches already shrink by themselves under 24 GB of RAM (issue #1520).'
    foreach ($pair in $Set) {
        if ($pair -match 'VICTORY_RESIDENCY_PRIORITY\s*=\s*1') {
            Write-Line 'WARN' 'VICTORY_RESIDENCY_PRIORITY=1 given: on an RTX 4060 Laptop with 16 GB of RAM it ended in a lost device.'
        }
    }
}

# ---------------------------------------------------------------------------------------------------------------
# What the F1 menu saved: a saved choice wins over the launcher's options
# ---------------------------------------------------------------------------------------------------------------
$sizes = @{ quality = '720'; balanced = '626'; performance = '540' }
$menuFile = Join-Path $vhome 'victory-settings.txt'
if (Test-Path -LiteralPath $menuFile) {
    $text = [IO.File]::ReadAllText($menuFile)
    $saved = @{}
    foreach ($line in ($text -split "`r?`n")) {
        if ($line -match '^\s*(VICTORY_[A-Z0-9_]+)\s*=(.*)$') { $saved[$Matches[1]] = $Matches[2].Trim() }
    }
    if ($saved['VICTORY_MENU_CONSOLE'] -eq 'series-x') {
        Write-Line 'WARN' 'The F1 menu saved SERIES X, which wins over this launcher. Series X needs about 8 GB of VRAM by itself.'
        if ($Check) {
            Write-Host  '         Not changed (-Check). Run without -Check to switch it, or pick F1 > CONSOLE > SERIES S (FASTER).'
        } elseif (Read-YesNo '         Switch the saved choice to Series S? (a copy of the file is kept)' $true) {
            Copy-Item -LiteralPath $menuFile -Destination "$menuFile.before-laptop" -Force
            $new = [regex]::Replace($text, '(?m)^(\s*VICTORY_MENU_CONSOLE\s*=\s*)series-x', '${1}series-s')
            [IO.File]::WriteAllText($menuFile, $new, (New-Object System.Text.UTF8Encoding $false))
            Write-Line 'OK' "Saved choice switched to Series S (the old file: $menuFile.before-laptop)"
        } else {
            Write-Line 'WARN' 'Kept: the game starts in Series X. Expect black areas and missing textures on an 8 GB card.'
        }
    } elseif ($saved['VICTORY_MENU_CONSOLE'] -eq 'series-s') {
        Write-Line 'OK' 'The F1 menu''s saved console: Series S'
    }
    if ($saved['VICTORY_MENU_DLSS'] -eq 'off') {
        Write-Line 'WARN' 'The F1 menu saved DLSS OFF, which wins over -Dlss: no DLSS and no frame generation. Turn DLSS on in F1.'
    }
    $savedRes = $saved['VICTORY_MENU_S_RES']
    if ($savedRes -and $sizes[$Dlss] -and $savedRes -ne $sizes[$Dlss]) {
        Write-Line 'INFO' ("The F1 menu saved a Series S picture of {0} lines, which wins over -Dlss {1} ({2} lines). Change it in F1." -f $savedRes, $Dlss, $sizes[$Dlss])
    }
    $savedFg = $saved['VICTORY_MENU_FRAMEGEN']
    if ($null -ne $savedFg -and $savedFg -ne '') {
        $fgText = if ($savedFg -eq '0') { 'off' } else { "${savedFg}x" }
        Write-Line 'INFO' "The F1 menu saved frame generation $fgText, which wins over the launcher's choice."
    }
}

# ---------------------------------------------------------------------------------------------------------------
# Not enough commit: stop here unless told otherwise
# ---------------------------------------------------------------------------------------------------------------
if ($commitShort -and -not $Check) {
    Write-Host ''
    if (-not (Read-YesNo 'Windows cannot give the game the memory it needs, so it is likely to close while loading. Start anyway?' $false)) {
        Write-Host 'Not started. Run Set-PageFile.cmd, restart Windows, then Play-Laptop.cmd again.'
        exit 3
    }
}

# ---------------------------------------------------------------------------------------------------------------
# Hand over to play-rig.ps1
# ---------------------------------------------------------------------------------------------------------------
$rigArgs = @{ SeriesS = $true; Dlss = $Dlss; Preload = $Preload }
if ($Exe) { $rigArgs.Exe = $Exe }
if ($Victory) { $rigArgs.Victory = $Victory }
if ($NoFrameGen) { $rigArgs.NoFrameGen = $true }
elseif ($askFrameGen) { $rigArgs.FrameGen = 2 }
if ($Fps -gt 0) { $rigArgs.Fps = $Fps }
if ($Check) { $rigArgs.Check = $true }
if ($Watch) { $rigArgs.Watch = $true }
if ($Yes) { $rigArgs.Yes = $true }
# Ours first, then -Set as given: play-rig.ps1 takes the last value of a switch, so yours win.
$setList = @()
foreach ($k in $switches.Keys) { $setList += "$k=$($switches[$k])" }
$setList += $Set
if ($setList.Count) { $rigArgs.Set = [string[]]$setList }

$shownArgs = @('-SeriesS', "-Dlss $Dlss")
if ($NoFrameGen) { $shownArgs += '-NoFrameGen' } elseif ($askFrameGen) { $shownArgs += '-FrameGen 2' }
if ($Fps -gt 0) { $shownArgs += "-Fps $Fps" }
if ($setList.Count) { $shownArgs += ('-Set ' + ($setList -join ',')) }
Write-Host ''
Write-Host ("Handing over to play-rig.ps1: {0}   (VICTORY_ADAPTER={1})" -f ($shownArgs -join ' '), $env:VICTORY_ADAPTER)
Write-Host ''
& $rigScript @rigArgs
$code = $LASTEXITCODE
if ($null -eq $code) { $code = 0 }
exit $code

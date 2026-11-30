# VIctory-NVIDIA on an RTX 4060 laptop

A launcher for [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) set up for a
**GeForce RTX 4060 Laptop GPU (8 GB)**. It changes no code in the layer and none of the title's
files. It picks the settings that fit an 8 GB laptop card and checks the things that differ on a
gaming laptop, then starts the game through the project's own `scripts\play-rig.ps1`. That keeps
the project's memory checks, shader preload and run summaries.

You still need your own dump of the title's Xbox Series build v1.0.2.1. Nothing here helps get one.

## Install

### The easy way: one paste

1. Open **Windows PowerShell**: press Start, type `PowerShell` and open it.
2. Paste this line and press Enter:

   ```powershell
   $f = "$env:TEMP\victory-laptop-install.ps1"; Invoke-WebRequest -UseBasicParsing 'https://raw.githubusercontent.com/harikrishnan-Design/hk2/refs/heads/claude/practical-einstein-wqm0sg/victory-laptop/install.ps1' -OutFile $f; powershell -NoProfile -ExecutionPolicy Bypass -File $f
   ```

3. It downloads VIctory-NVIDIA's scripts (no game files) into `D:\VIctory-NVIDIA` and adds these
   files where they belong. It also puts four shortcuts on the Desktop:
   - **VIctory - Play**
   - **VIctory - Set page file**
   - **VIctory - Get victory.exe**
   - **VIctory - Laptop report**
4. At the end a file window opens. Go to your game folder, click `game_scarlett_master.exe`, then
   **Open**. The newest `victory.exe` is downloaded next to it and checked against the fingerprint
   (SHA-256) GitHub lists for it. Both paths are remembered, so nothing asks for them again.

Running the same paste again later updates everything. When VIctory-NVIDIA has a new version,
double-click **VIctory - Get victory.exe**: the old one is kept as `victory-old.exe`.

`victory.exe` isn't signed, so Windows may say "unknown publisher" at the first start: click
**More info**, then **Run anyway**. The fingerprint check shows it's the file on the project's
release page. It doesn't prove the program is safe, and it wasn't checked against the source code.

Keep the game folder outside `D:\VIctory-NVIDIA`: the project's tools refuse game files inside their own folder.

### By hand

Copy the `.cmd` files into a VIctory-NVIDIA checkout and `scripts\*.ps1` into its `scripts` folder,
beside `play-rig.ps1`. Then put the release's `victory.exe` next to `game_scarlett_master.exe`, by
hand or with `Get-Victory.cmd`.

**With only `victory.exe`** (no checkout): put `Play-Laptop-Simple.cmd` next to `victory.exe` and
`game_scarlett_master.exe`. It sets the same switches but runs none of the checks.

## Tuning it to your laptop

`Laptop-Report.cmd` (with `scripts\laptop-report.ps1`) only reads. It collects:

- the laptop model, CPU, RAM modules and free slots;
- the GPUs and screens, and the RTX card's power limit;
- Windows' commit and page file, and the programs using the most memory now;
- power mode and disks;
- VIctory's saved settings, the end of its crash log and the key lines of its newest log.

It saves all that to the Desktop as `victory-laptop-report.txt` and puts it on the clipboard. Your
user name and PC name are replaced by `<user>` and `<pc>`. Read it, then paste it into the chat to
get the settings tuned to that laptop. It's most useful after one run of the game.

## Your laptop: ASUS ROG Strix G16 (G614JV)

i7-13650HX (6 performance + 8 efficiency cores, 20 threads), RTX 4060 Laptop GPU at 140 W (the
highest power limit this chip comes with), 16 GB DDR5 as 2 x 8 GB, a 1 TB NVMe SSD, Windows 11.
Its report showed:

| | Now | Do |
|---|---|---|
| Page file | Managed by Windows; commit limit 31 GB | Run `Set-PageFile.cmd` and restart. It sets 41,984 MB on C: (138 GB free), for about 56 GB in all. |
| GPU scheduling | Not set in the registry | Settings > System > Display > Graphics > advanced/default graphics settings. Switch "Hardware-accelerated GPU scheduling" on (off and on again if it already shows On), then restart. |
| Memory compression | Unknown: Windows only shows it to an administrator | `Set-PageFile.cmd` shows it and turns it on if it's off. |
| Power | Charger in, Windows set to Best performance | Also Armoury Crate > Operating Mode > **Turbo** while playing. |
| Screens | 1920x1080 60 Hz on the RTX card; built-in 1920x1200 165 Hz on Intel UHD | See below. |
| Memory in use before the game | About 10 GB of commit with nothing of VIctory running | Close what you can before playing: browser, Discord, launchers. |

**Which screen:** the Series S picture is 1920x1080.

- **The 1080p monitor** is on the RTX card already, and the picture fits it pixel for pixel. Make
  it the main display (Settings > System > Display) so the game opens there. 60 Hz is enough here:
  the layer renders well under 30 fps and frame generation doubles that.
- **The built-in screen** is 16:10, so the 16:9 picture doesn't fill it exactly. It's wired to
  Intel UHD unless Armoury Crate > GPU Mode is **Ultimate** (the MUX switch; it asks to restart).
  **Standard** works too, a little slower. **Never Eco**: it switches the RTX card off.

**What `Play-Laptop.cmd` picks on it:**

- Series S with DLSS Quality: a 720p scene upscaled to 1920x1080.
- DLSS frame generation 2x.
- `VICTORY_ADAPTER=4060`.
- `VICTORY_PIPELINE_WORKERS=2` (the layer's own choice here would be 8).
- `VICTORY_PRELOAD_JOBS=3`. The default would be 13 compiler processes at once, which is far too many for 16 GB.

**More RAM:** both slots hold 8 GB modules, so 32 GB means replacing them with two 16 GB DDR5
SO-DIMMs. The i7-13650HX runs memory at 4800 MT/s at most, which is why your 5600-rated modules
show 4800; 5600-rated replacements will run at 4800 too.

## What it sets, and why

| Setting | Why |
|---|---|
| Series S profile (`--series-s`) | Series X at 1440p needs about 8 GB of VRAM on its own. Series S renders a 1280x720 scene, and its render targets peaked at about 0.4 GB on an RTX 4060 Laptop (the project's own notes in `resource.rs`). |
| DLSS Quality | On Series S, Quality is the 720p scene. `-Dlss balanced` gives 626p and `-Dlss performance` gives 540p. |
| DLSS frame generation 2x | The RTX 4060 Laptop supports it. The layer renders well under 60 fps, so this is where smoothness comes from. `-NoFrameGen` turns it off if the input lag bothers you. |
| `VICTORY_ADAPTER=4060` | Pins the game to the RTX card. The layer skips an integrated GPU only when it reports under 2 GB of its own memory, and the Radeon graphics in many AMD laptop CPUs report 2 GB or more, which would put the game on the wrong GPU. |
| `VICTORY_PIPELINE_WORKERS=2` (under 24 GB of RAM) | The game builds 2 pipelines at a time instead of up to 8, so less memory is in use at once. |
| `VICTORY_PRELOAD_JOBS=3` (under 24 GB of RAM) | The shader preload runs 3 compiler processes at once instead of two thirds of the CPU's threads (about 10 on a 16-thread laptop CPU). Each can take gigabytes. |
| `VICTORY_RESIDENCY_PRIORITY` left off | On an RTX 4060 Laptop with 16 GB of RAM, a tester lost the graphics device with it on (`host.rs`). |

It also checks, and tells you what to change:

- **The RTX card is switched on.** Eco mode or an "integrated only" GPU mode in the laptop maker's app hides it.
- **The charger is plugged in.** On battery, the GPU and CPU get a fraction of their power.
- **Windows power mode** is set to Best performance. Also put the maker's app (Armoury Crate,
  Legion Space or Vantage, OMEN Gaming Hub, MSI Center, ...) in its Performance or Turbo mode.
- **Which GPU drives the screen.** Hybrid (Optimus) mode works, frame generation included. If your
  laptop has a MUX switch (a dGPU, Discrete or Ultimate mode), that mode is a little faster and has
  less lag.
- **Choices saved in the F1 menu.** A saved choice wins over the launcher. If F1 saved SERIES X, it
  offers to switch the saved choice to Series S, keeping a copy of the old settings file.
- **Windows' graphics preference** for `victory.exe`. `-FixGpuPreference` sets it to High
  performance. You can undo that in Settings > System > Display > Graphics.

`play-rig.ps1` then runs its own checks. These include:

- free commit memory, and the page file size to set if it's short;
- hardware-accelerated GPU scheduling, which frame generation needs;
- `victory.exe` processes left running from an earlier start.

## 16 GB of RAM

The project asks for 32 GB, but it runs on 16 GB with the steps below. What 16 GB is short of is
mostly *commit*: the memory Windows promises programs, which is RAM plus the page file. `victory.exe`
wants RAM and page file together to reach **52 GB**, because the project's test PC commits about
48 GB in all while the game runs. Past Windows' limit, allocations fail and the game closes, usually
while loading a scene.

**Once:**

1. **Page file.** Run `Set-PageFile.cmd` and restart Windows. It shows what's set now and asks
   before changing anything, then asks for administrator rights. It sets a fixed page file on the
   Windows drive so that RAM + page file reach about 56 GB: about 40 GB of page file on 16 GB of RAM.
   The file's minimum and maximum sizes are the same, so it never has to grow during a load. The
   drive needs that much free space plus 10 GB; it stops if there isn't room.
   - `Set-PageFile.cmd -Check` only shows the current settings.
   - `Set-PageFile.cmd -Undo` goes back to Windows managing the page file.
   - By hand: `sysdm.cpl` > Advanced > Performance > Settings > Advanced > Virtual memory > Change.
     Untick "Automatically manage", pick the drive, and set Custom size to 40960 and 40960.
2. **Memory compression** should be on (it's the Windows default). `Set-PageFile.cmd` turns it back
   on if it's off. It keeps more of the game in RAM instead of the page file.
3. **RAM held back for the integrated GPU.** Many AMD laptops reserve 2-4 GB of RAM for the
   integrated graphics ("UMA frame buffer size" in the BIOS), leaving 12-14 GB for Windows.
   `Play-Laptop.cmd` says so if it sees this. The RTX card draws the game, so set it to the
   smallest size (512 MB or Auto) if your BIOS offers the option.

**Every time:** close the browser, Discord, launchers and anything else you don't need. On 16 GB,
every gigabyte they hold is one the game takes from the page file instead.

**What the launcher does on 16 GB:**

- It sets the two switches in the table above. Both trade time for memory, so the first preload is
  slower.
- If RAM and page file can't reach 52 GB, it doesn't start the game (unless you say so) and tells
  you to run `Set-PageFile.cmd`.
- The layer already keeps its own caches small on PCs with under 24 GB of RAM, by itself. This
  came from a crash report on a 16 GB PC (issue #1520), so there's nothing to set for those.

**What to expect:** on a 32 GB PC the game fills nearly all of the RAM. The project's notes say
about 3 GB stays free while it runs. So on 16 GB a large part of it sits in the page file. Expect
more stutter than on 32 GB, mostly while it streams new areas and in the first minutes. An NVMe SSD
helps a lot. 32 GB of RAM is still the real fix.

## What to expect

The layer is limited by the CPU. The project's test desktop (Ryzen 7 7800X3D) renders 27-30 fps.
A tester's laptop with a Ryzen 7 H 260 measured a median of about 19-20 fps (`cores.rs`). With
frame generation 2x, that shows about twice as many frames, with the input lag of the lower rate.
The first start of each new `victory.exe` builds every shader first. That takes a while, once.

## Options

| | |
|---|---|
| `-Check` | The checks and the command only. Nothing is started or changed. |
| `-Dlss quality` / `balanced` / `performance` | The Series S scene size: 720p, 626p or 540p. |
| `-NoFrameGen` | No frame generation. |
| `-Fps N` | A frame-rate cap. |
| `-FixGpuPreference` | Set Windows' graphics preference for `victory.exe` to High performance. |
| `-Watch` | A second window that shows fps, VRAM, temperature and memory every minute. On a laptop, GPU temperature alerts at 84 C are normal: these GPUs run up to about 87 C. |
| `-Preload yes` / `no` | The shader preload, now or not this time. |
| `-Set VICTORY_X=1` | Add or override any switch. Yours win over the launcher's. |
| `-Exe`, `-Victory` | The paths to `game_scarlett_master.exe` and `victory.exe`. They are remembered. |

After a run, `scripts\play-rig.ps1 -Summary` reads its log: fps, stalls, memory and crashes.

## If something goes wrong

- **Black areas or missing textures:** press F3 and watch the VRAM line. Try `-Dlss performance`,
  and check that F1 didn't save SERIES X.
- **Closes while loading a scene:** commit memory ran out. Run `Set-PageFile.cmd -Check` and check
  that RAM + page file reach 52 GB, then close other programs. Event Viewer > Windows Logs > System
  shows a "Resource-Exhaustion-Detector" event 2004 at that time if this was the cause. See the
  project's `docs\windows-memory.md`.
- **The first shader preload closes or freezes the PC:** lower the preload processes further with
  `-Set VICTORY_PRELOAD_JOBS=2` (or `=1`). What is done is kept, so the next try goes on from there.
- **Runs on the integrated GPU:** the log's `host device on the card` line names the adapter. Set
  `VICTORY_ADAPTER` to a part of the RTX card's name.

## Status

Written from the project's source and its testers' notes on the RTX 4060 Laptop, other 8 GB cards
and 16 GB PCs. None of it has been run on Windows here: no Windows machine, GPU or game was
available, and the PowerShell couldn't be checked by a PowerShell interpreter. Run
`Set-PageFile.cmd -Check` and `Play-Laptop.cmd -Check` first; both only read.

`VICTORY_PRELOAD_JOBS=3` is an estimate, not a measurement: the project doesn't record how much
memory one preload process takes.

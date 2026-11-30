# VIctory-NVIDIA on an RTX 4060 laptop

A launcher for [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) set up for a
**GeForce RTX 4060 Laptop GPU (8 GB)**. It changes no code in the layer and none of the title's
files. It picks the settings that fit an 8 GB laptop card and checks the things that differ on a
gaming laptop, then starts the game through the project's own `scripts\play-rig.ps1`. That keeps
the project's memory checks, shader preload and run summaries.

You still need your own dump of the title's Xbox Series build v1.0.2.1. Nothing here helps get one.

## Install

**With a checkout of VIctory-NVIDIA** (Code > Download ZIP, or `git clone`), and a `victory.exe`
from its releases beside `game_scarlett_master.exe` (or one you built):

1. Copy `Play-Laptop.cmd` into the VIctory-NVIDIA folder.
2. Copy `scripts\play-laptop.ps1` into its `scripts` folder, beside `play-rig.ps1`.
3. Double click `Play-Laptop.cmd`. The first time, it asks for the path to `game_scarlett_master.exe`.
   It also offers NVIDIA's DLSS download and a shader preload: say yes to both.

**With only the release's `victory.exe`** (no checkout): put `Play-Laptop-Simple.cmd` beside
`victory.exe` and `game_scarlett_master.exe` and double click it. It sets the same switches but
runs none of the checks.

## What it sets, and why

| Setting | Why |
|---|---|
| Series S profile (`--series-s`) | Series X at 1440p needs about 8 GB of VRAM on its own. Series S renders a 1280x720 scene, and its render targets peaked at about 0.4 GB on an RTX 4060 Laptop (the project's own notes in `resource.rs`). |
| DLSS Quality | On Series S, Quality is the 720p scene. `-Dlss balanced` gives 626p and `-Dlss performance` gives 540p. |
| DLSS frame generation 2x | The RTX 4060 Laptop supports it. The layer renders well under 60 fps, so this is where smoothness comes from. `-NoFrameGen` turns it off if the input lag bothers you. |
| `VICTORY_ADAPTER=4060` | Pins the game to the RTX card. The layer skips an integrated GPU only when it reports under 2 GB of its own memory, and the Radeon graphics in many AMD laptop CPUs report 2 GB or more, which would put the game on the wrong GPU. |
| `VICTORY_PIPELINE_WORKERS=2` (under 24 GB of RAM) | Builds fewer shader pipelines at once, so less memory is in use at once. Most RTX 4060 laptops ship with 16 GB. |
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

## One-time Windows set-up for a 16 GB laptop

The game and the layer commit about 32 GB of memory. On 16 GB of RAM, Windows needs a page file
big enough that its commit limit reaches about RAM + 32 GB:

1. Run `sysdm.cpl`, then go to Advanced > Performance > Settings > Advanced > Virtual memory > Change.
2. Turn off "Automatically manage", select the SSD, choose "Custom size" and set at least 32768 MB.
3. Restart Windows.

`Play-Laptop.cmd -Check` prints the exact number for your laptop.

Expect some stutter from paging on 16 GB. 32 GB of RAM is what the project asks for.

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
- **Closes while loading a scene:** commit memory ran out. Fix the page file (above) and close other
  programs. See the project's `docs\windows-memory.md`.
- **Runs on the integrated GPU:** the log's `host device on the card` line names the adapter. Set
  `VICTORY_ADAPTER` to a part of the RTX card's name.

## Status

Written from the project's source and its testers' notes on RTX 4060 Laptop and other 8 GB cards.
It hasn't been run on Windows here: no Windows machine, GPU or game was available, and the
PowerShell couldn't be parsed by a PowerShell interpreter.

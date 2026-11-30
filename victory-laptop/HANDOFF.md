# Handoff: VIctory-NVIDIA on this laptop

For a Claude Code session that runs **on the laptop itself**. It carries on from a cloud session that
couldn't reach the laptop: its Remote Control folders weren't offered to cloud sessions. Read all of
this before acting. The files it names are in `D:\VIctory-NVIDIA`, and in the GitHub repo
`harikrishnan-Design/hk2`, branch `claude/practical-einstein-wqm0sg`, folder `victory-laptop/`. That
repo is **public**.

## The goal

Run [VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) on this laptop. It's a GPL-3
compatibility layer that runs the **Xbox Series build v1.0.2.1 of Grand Theft Auto VI**
(`game_scarlett_master.exe`, title id `7952987A`) natively on Windows. It isn't an emulator: the
title's x86-64 code runs directly. The layer replaces the console's system libraries
(`crates/victory-hle`), turns D3D12.X into PC D3D12 (`crates/victory-gpu`), and translates the AMD
GPU shaders to DXIL (`crates/victory-shader`). It adds DLSS, DLSS frame generation and FSR 3.

**Rules:**

- The user must use their own dump of the game. Never help obtain game files, and never put game
  files, dumps, logs with game data or screenshots in any repo.
- The project's own tools refuse game files under any folder that holds `.victory-root`, including
  `D:\VIctory-NVIDIA`. The game must stay outside it.

**Safety review (done in the cloud session):**

- The source is clean: no obfuscation, persistence or telemetry, and the title's networking is held
  to loopback (`crates/victory-hle/src/modules/net.rs`).
- Its download scripts fetch only NVIDIA, AMD and Microsoft files and the MFG Unlocker mod, each
  pinned by SHA-256 (and by Authenticode signature where it applies).
- The release `victory.exe` is **unsigned and was not compared with the source**. Say so when it
  comes up.

## The laptop (its own report, 2026-11-30)

- **Model:** ASUS ROG Strix G16, G614JV. Windows 11 Home, build 26300.
- **CPU:** i7-13650HX, 6 performance and 8 efficiency cores, 20 threads.
- **GPU:** RTX 4060 Laptop, 8 GB, 140 W maximum power limit, driver 621.24.
- **Integrated GPU:** Intel UHD.
- **RAM:** 16 GB as 2 x 8 GB DDR5 at 4800 MT/s. Both slots are used, and 4800 is this CPU's limit
  (the modules are rated 5600).
- **Screens:**
  - an external 1920x1080 60 Hz monitor on the RTX card;
  - the built-in 1920x1200 165 Hz panel on Intel UHD (hybrid mode).
- **Page file:** commit limit 31.1 GB, managed by Windows. About 10 GB of commit was in use before
  anything of VIctory ran.
- **GPU scheduling:** the `HwSchMode` registry value is **missing**.
- **Power:** plugged in, Windows power mode Best performance.
- **Storage:** one 1 TB NVMe (WD SN560): C: has 138 GB free, D: has 176 GB free.
- **Memory compression:** unknown; Windows shows it only to an administrator.

## What was built (in `victory-laptop/`; installed in `D:\VIctory-NVIDIA`)

`install.ps1` was run, from an administrator PowerShell. It downloaded VIctory-NVIDIA `main` into
`D:\VIctory-NVIDIA` and copied these in: the `.cmd` files into the folder root, `scripts\*.ps1` into
`scripts\`, and `README.md` as `LAPTOP-README.md`. It made Desktop shortcuts, then ran
`get-victory.ps1`.

| File | Does |
|---|---|
| `Play-Laptop.cmd`, `scripts\play-laptop.ps1` | Checks the laptop, then hands over to the project's `scripts\play-rig.ps1`. It passes `-SeriesS -Dlss quality -FrameGen 2`, sets `VICTORY_ADAPTER=4060` in the environment, and adds `-Set VICTORY_PIPELINE_WORKERS=2,VICTORY_PRELOAD_JOBS=3` under 24 GB of RAM. It won't start if RAM + page file can't reach 52 GB. `-Check` only reads. |
| `Set-PageFile.cmd`, `scripts\set-pagefile.ps1` | Sets a fixed page file on C:, initial = maximum. Here that's 41,984 MB, for about 56 GB in all. Turns memory compression on if it's off. It elevates only for the change, and puts automatic management back if any step fails. `-Check` and `-Undo` are also available. |
| `Get-Victory.cmd`, `scripts\get-victory.ps1` | You pick `game_scarlett_master.exe` in a file window. It downloads the newest release `victory.exe` next to it, checked against the SHA-256 GitHub lists, keeps the old one as `victory-old.exe`, and writes both paths to `%LOCALAPPDATA%\victory\rig-launcher.json`, the file `play-rig.ps1` remembers paths in. |
| `Laptop-Report.cmd`, `scripts\laptop-report.ps1` | Read-only report to the Desktop and the clipboard. A local session can run the checks itself instead. |
| `Play-Laptop-Simple.cmd` | `victory.exe play --series-s --dlss quality --framegen 2 --set VICTORY_PIPELINE_WORKERS=2 --set VICTORY_PRELOAD_JOBS=3`, with no checks. |

## Facts from the source behind the settings (paths in the VIctory-NVIDIA tree)

**Memory:**

- `apps/victory/src/play.rs`: `MEMORY_NEEDED_GB = 52`, the RAM + page file that `victory.exe` warns
  under. The project's test PC commits about 48 GB while the game runs.
- `crates/victory-gpu/src/residency.rs` `small_host_ram()`: under 24 GiB of RAM the layer already
  shrinks its own caches (issue #1520). Nothing needs setting for those.
- `crates/victory-gpu/src/pipeline/make.rs`: pipeline workers default to up to 8 on PCs with 32 GB
  or less.
- `apps/victory/src/warm.rs`: the preload's default is two thirds of the CPU's threads in
  processes, 13 on this laptop. `VICTORY_PRELOAD_JOBS` reaches the preload process through the
  environment. Setting it to 3 is an **estimate**: no per-process memory figure exists.
- `crates/victory-gpu/src/host.rs`: `VICTORY_RESIDENCY_PRIORITY` lost the device on an RTX 4060
  Laptop with 16 GB of RAM. Keep it off.
- `crates/victory-gpu/src/resource.rs`: on Series S the render targets peak near 0.4 GB, while
  Series X at 1440p needs about 8 GB of VRAM. So use Series S on an 8 GB card.

**Picture and GPU:**

- `apps/victory/src/run.rs`: Series S outputs 1920x1080. DLSS Quality there is a 720p scene;
  balanced is 626p and performance is 540p. No DLAA on Series S.
- `crates/victory-shader/src/emit/host.rs` `pick_adapter`: the layer skips an integrated GPU only
  when it reports under 2 GiB of its own memory, unless `VICTORY_ADAPTER` names one.
  `VICTORY_ADAPTER` is among the variables `victory play` keeps (`KEPT` in `play.rs`).
- `play-rig.ps1` reads a missing `HwSchMode` as "off" and drops frame generation. The layer asks
  Streamline itself, and its start notice says `DLSS FRAME GEN: WINDOWS GPU SCHEDULING (HAGS) IS OFF`
  when it really is off.

**Saved settings:**

- `apps/victory/src/play.rs` `settings()`: choices saved in F1 (`%LOCALAPPDATA%\victory\victory-settings.txt`,
  `VICTORY_MENU_*`) win over launcher options. `VICTORY_MENU_S_RES` decides the Series S DLSS mode.
  `play-laptop.ps1` warns about these and offers to switch a saved `series-x`.

## Where it stood

1. `install.ps1` finished steps 1-3. `get-victory.ps1` opened its file window at `D:\VIctory-NVIDIA`.
   The user hadn't picked the game file yet, and **it isn't known whether the game dump is on this
   laptop at all**. Ask. If it is, help find `game_scarlett_master.exe` (outside
   `D:\VIctory-NVIDIA`) and run `Get-Victory.cmd`.
2. **Not done yet:**
   - `Set-PageFile.cmd`;
   - turning on Hardware-accelerated GPU scheduling (Settings > System > Display > Graphics >
     advanced graphics settings; off and on again if it shows On so the value is written);
   - a restart;
   - Armoury Crate: Operating Mode Turbo, GPU Mode Standard or Ultimate, never Eco;
   - choosing the main display (the 1080p monitor fits the Series S picture pixel for pixel);
   - the first start (`Play-Laptop.cmd`: yes to the DLSS download and the shader preload).
3. **Never run on Windows before:** `play-laptop.ps1`, `set-pagefile.ps1` and `laptop-report.ps1`.
   `install.ps1` and the start of `get-victory.ps1` did run. Run each with `-Check` first where it
   has one, and fix what fails. If a change is made to these files, also commit it to the hk2 branch
   above if a clone is available, or tell the user.

## How to work here

- Ask before any system change: page file, registry, BIOS advice, deleting files.
- Use Windows PowerShell 5.1 (`powershell`), as the `.cmd` files do.
- The scripts are ASCII with CRLF line endings; keep them that way.
- After the first play, read the newest log in `%LOCALAPPDATA%\victory\logs\` (and
  `scripts\play-rig.ps1 -Summary`) to tune from real numbers: fps, VRAM, commit, stalls. Change the
  DLSS mode, `VICTORY_PRELOAD_JOBS` and the screen choice based on those.

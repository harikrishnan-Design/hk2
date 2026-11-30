@echo off
rem Double click: checks this laptop, then starts the game with settings for an RTX 4060 Laptop GPU (8 GB):
rem Series S, DLSS Quality, DLSS frame generation 2x, the game kept on the RTX card (scripts\play-laptop.ps1,
rem which hands over to the project's own scripts\play-rig.ps1). ASCII only.
rem   Play-Laptop.cmd                       check, then play (asks once for game_scarlett_master.exe)
rem   Play-Laptop.cmd -Check                only the checks and the command
rem   Play-Laptop.cmd -Dlss performance     a smaller scene if the GPU is the limit
rem   Play-Laptop.cmd -NoFrameGen           no frame generation
rem   Play-Laptop.cmd -FixGpuPreference     also set Windows' graphics preference for victory.exe
setlocal
set "PS1=%~dp0scripts\play-laptop.ps1"
if not exist "%PS1%" (
  echo Not found: %PS1%
  echo Put play-laptop.ps1 in the scripts folder beside this file.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
echo.
pause

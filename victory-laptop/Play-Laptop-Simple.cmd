@echo off
rem For the "one file" way (only the release's victory.exe, no checkout): put this beside victory.exe and
rem game_scarlett_master.exe, then double click. RTX 4060 Laptop GPU (8 GB), 16 GB of RAM: Series S,
rem DLSS Quality, DLSS frame generation 2x, the game kept on the RTX card, 2 pipeline workers and 3 shader
rem preload processes at once (less memory at once). It runs none of Play-Laptop.cmd's checks: on 16 GB of
rem RAM run Set-PageFile.cmd once first (README).
rem The DLSS mode can be given: Play-Laptop-Simple.cmd performance   (quality, balanced or performance)
rem Choices saved in the F1 menu still win over these options.
setlocal
if not exist "%~dp0victory.exe" (
  echo Put this file beside victory.exe.
  pause
  exit /b 1
)
set "MODE=%~1"
if "%MODE%"=="" set "MODE=quality"
if not defined VICTORY_ADAPTER set "VICTORY_ADAPTER=4060"
"%~dp0victory.exe" play --series-s --dlss %MODE% --framegen 2 --set VICTORY_PIPELINE_WORKERS=2 --set VICTORY_PRELOAD_JOBS=3
echo.
pause

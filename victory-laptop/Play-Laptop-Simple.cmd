@echo off
rem For the "one file" way (only the release's victory.exe, no checkout): put this beside victory.exe and
rem game_scarlett_master.exe, then double click. RTX 4060 Laptop GPU (8 GB): Series S, DLSS Quality,
rem DLSS frame generation 2x, two pipeline workers (16 GB laptops), the game kept on the RTX card.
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
"%~dp0victory.exe" play --series-s --dlss %MODE% --framegen 2 --set VICTORY_PIPELINE_WORKERS=2
echo.
pause

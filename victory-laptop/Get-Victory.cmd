@echo off
rem Puts the newest victory.exe next to your game's game_scarlett_master.exe (scripts\get-victory.ps1). The first
rem time a window opens to pick the game file; it is remembered. Run it again for each new VIctory-NVIDIA release.
rem   Get-Victory.cmd          the remembered game folder (or pick it)
rem   Get-Victory.cmd -Pick    pick the game file again
setlocal
set "PS1=%~dp0scripts\get-victory.ps1"
if not exist "%PS1%" (
  echo Not found: %PS1%
  echo Put get-victory.ps1 in the scripts folder beside this file.
  pause
  exit /b 1
)
powershell -NoProfile -STA -ExecutionPolicy Bypass -File "%PS1%" %*
echo.
pause

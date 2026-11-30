@echo off
rem Read-only: a report of this laptop (hardware, Windows memory settings, power, VIctory's settings and newest
rem log) to paste into a chat, so the launcher can be tuned to it. Changes nothing. Saved to the Desktop as
rem victory-laptop-report.txt and put on the clipboard. Your user name and the PC's name are replaced by
rem <user> and <pc>; read it before you paste it. ASCII only.
setlocal
set "PS1=%~dp0scripts\laptop-report.ps1"
if not exist "%PS1%" (
  echo Not found: %PS1%
  echo Put laptop-report.ps1 in the scripts folder beside this file.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
echo.
pause

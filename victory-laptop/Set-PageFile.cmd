@echo off
rem Sets a fixed Windows page file big enough for VIctory-NVIDIA on 16 GB of RAM (scripts\set-pagefile.ps1):
rem RAM + page file about 56 GB, about 40 GB of page file on 16 GB of RAM. Asks first, then for administrator
rem rights. Restart Windows afterwards. ASCII only.
rem   Set-PageFile.cmd                 set it
rem   Set-PageFile.cmd -Check          only show what is set now
rem   Set-PageFile.cmd -SizeMB 49152   another size
rem   Set-PageFile.cmd -Undo           back to "Automatically manage paging file size for all drives"
setlocal
set "PS1=%~dp0scripts\set-pagefile.ps1"
if not exist "%PS1%" (
  echo Not found: %PS1%
  echo Put set-pagefile.ps1 in the scripts folder beside this file.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" %*
echo.
pause

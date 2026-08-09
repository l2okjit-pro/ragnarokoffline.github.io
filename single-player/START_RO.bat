@echo off
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\HOKADIW-RO.ps1" -Action Start
if errorlevel 1 pause
endlocal

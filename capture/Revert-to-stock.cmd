@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Manage-Tuning.ps1" -Mode Revert
if errorlevel 1 (pause & exit /b 1)
pause

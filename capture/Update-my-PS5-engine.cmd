@echo off
setlocal
if "%~1"=="" (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Switch-PS5-engine.ps1" -Mode Install
) else (
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Switch-PS5-engine.ps1" -Mode Install -Root "%~f1"
)
if errorlevel 1 (
    pause
    exit /b 1
)
pause

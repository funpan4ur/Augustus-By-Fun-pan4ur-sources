@echo off
setlocal EnableExtensions
title Augustus Pasta - Package Release
cd /d "%~dp0"

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0package-release.ps1" %*
set "RC=%ERRORLEVEL%"

echo.
if not "%RC%"=="0" (
    echo Packaging FAILED with exit code %RC%.
    pause
) else (
    echo Packaging finished. See the dist folder.
    pause
)
exit /b %RC%

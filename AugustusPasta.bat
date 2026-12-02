@echo off
setlocal EnableExtensions
title Augustus Pasta

rem ============================================================
rem  Augustus Pasta launcher
rem  Console menu: press 1..6 and Enter.
rem ============================================================

set "ROOT=%~dp0"

if not exist "%ROOT%AugustusPasta.ps1" (
    echo.
    echo  AugustusPasta.ps1 was not found next to this file.
    echo  Restore the launcher files and try again.
    echo.
    pause
    exit /b 1
)

powershell.exe -NoProfile -ExecutionPolicy Bypass -NoLogo -File "%ROOT%AugustusPasta.ps1"
if errorlevel 1 pause
exit /b 0

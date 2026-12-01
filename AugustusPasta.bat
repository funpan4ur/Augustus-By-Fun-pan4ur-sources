@echo off
setlocal EnableExtensions
title Augustus Pasta

rem ============================================================
rem  Augustus Pasta launcher
rem  Opens the neon GUI without a console window.
rem ============================================================

set "ROOT=%~dp0"

if not exist "%ROOT%AugustusPasta.vbs" (
    echo.
    echo  AugustusPasta.vbs was not found next to this file.
    echo  Restore the launcher files and try again.
    echo.
    pause
    exit /b 1
)

start "" wscript.exe "%ROOT%AugustusPasta.vbs"
exit /b 0

@echo off
setlocal EnableExtensions
title Augustus Pasta - Build
cd /d "%~dp0"

echo ============================================================
echo   Augustus Pasta  //  rebuild
echo ============================================================
echo.
echo Working directory: %CD%
echo.

if not exist "%~dp0gradlew.bat" (
    echo gradlew.bat was not found. Cannot build.
    echo.
    pause
    exit /b 1
)

call "%~dp0gradlew.bat" build
set "RC=%ERRORLEVEL%"

echo.
if not "%RC%"=="0" (
    echo Build FAILED with exit code %RC%.
    echo.
    echo Read the Gradle output above for the exact error.
    echo Press any key to close this window...
    pause >nul
) else (
    echo Build completed successfully.
)

exit /b %RC%

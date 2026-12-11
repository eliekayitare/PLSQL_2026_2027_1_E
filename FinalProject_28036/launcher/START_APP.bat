@echo off
setlocal
cd /d "%~dp0"
call "%~dp0launcher\RUN.bat" start %*
if errorlevel 1 (
    echo.
    pause
    exit /b 1
)

@echo off
setlocal
cd /d "%~dp0"
call "%~dp0launcher\RUN.bat" stop
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" pause
exit /b %RESULT%

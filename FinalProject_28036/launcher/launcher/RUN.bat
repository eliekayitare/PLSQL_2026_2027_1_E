@echo off
setlocal
set "SOCIAL_APP_PY=%~dp0..\..\.venv\Scripts\python.exe"
if exist "%SOCIAL_APP_PY%" goto run
set "SOCIAL_APP_PY=%~dp0..\..\..\.venv\Scripts\python.exe"
if exist "%SOCIAL_APP_PY%" goto run
set "SOCIAL_APP_PY=%USERPROFILE%\Documents\FinalProject_28036\.venv\Scripts\python.exe"
if exist "%SOCIAL_APP_PY%" goto run
where py.exe >nul 2>nul
if not errorlevel 1 (
    py -3 "%~dp0manage.py" %*
    exit /b
)
where python.exe >nul 2>nul
if not errorlevel 1 (
    python "%~dp0manage.py" %*
    exit /b
)
echo Python was not found. Restore the project .venv or use the setup steps in README.md.
exit /b 1
:run
"%SOCIAL_APP_PY%" "%~dp0manage.py" %*
exit /b %ERRORLEVEL%

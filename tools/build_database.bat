@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0build_database.ps1"
pause

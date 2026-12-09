@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_sql.ps1" after_load.sql
pause

@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run_sql.ps1" fix_run.sql
pause

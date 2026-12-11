@echo off
REM Starts the web app (and Ollama if it is installed). Works from any folder.
cd /d "%~dp0"
where ollama >nul 2>&1 && (
    tasklist /fi "imagename eq ollama.exe" | find /i "ollama.exe" >nul || start "" /min ollama serve
)
ping -n 4 127.0.0.1 >nul
python -m streamlit run app\streamlit_app.py

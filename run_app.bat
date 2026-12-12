@echo off
cd /d "%~dp0"
streamlit run app.py --theme.base light --theme.primaryColor "#1F2937" --theme.backgroundColor "#FFFFFF" --theme.secondaryBackgroundColor "#F2F4F7" --theme.textColor "#101828"

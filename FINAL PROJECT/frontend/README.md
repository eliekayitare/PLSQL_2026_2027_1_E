# Frontend

This folder contains the browser-facing files for FindBack:

- `templates/website/` contains the login page and dashboard shell.
- `templates/analysis/` contains report submission, charts, and recovery views.
- `templates/prediction/` contains the forecast panel.
- `templates/ai_assistant/` contains the AI chat panel.
- `static/website/` contains dashboard browser behavior.
- `static/ai_assistant/` contains the AI chat browser behavior.

Flask serves templates and static files from this folder. Start the application from the project root with `py -3 .\app.py`.

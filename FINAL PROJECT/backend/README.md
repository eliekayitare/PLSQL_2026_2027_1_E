# Backend

This folder contains the Flask application and server-side feature modules:

- `website/` handles authentication and the dashboard route.
- `analysis/` reads analytics and chart data and handles report submission.
- `prediction/` compares and calculates lost-report forecasts.
- `ai_assistant/` calls the approved Oracle assistant procedure.
- `common/` provides Oracle settings, connections, and request guards.
- `app.py` creates the Flask application and connects it to the `frontend/` templates and static assets.

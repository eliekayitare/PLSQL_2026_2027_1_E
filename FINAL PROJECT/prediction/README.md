# Prediction feature

- `forecasting.py` contains the moving-average and linear-regression calculations, rolling holdout MAE comparison, monthly forecasts, and warning text.
- The dashboard panel for this feature is in `frontend/templates/prediction/predictions.html`.
- The analytics module reads forecast history through this package, and the AI assistant reuses the same forecast functions.

Keep the calculation in the backend and the display in the frontend so the page and assistant use the same prediction logic.

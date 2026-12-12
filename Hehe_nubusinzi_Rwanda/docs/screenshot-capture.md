# Website screenshot evidence

This document indexes the 19 genuine website screenshots captured from the configured local application. The images were organized and privacy-reviewed. Personal account identifiers have been redacted in selected screenshots; credentials, tokens, connection strings, and passwords are excluded.

## Preconditions

- Start the already-configured Oracle environment and Flask API.
- Start the Vite frontend and verify GET /api/health.
- Use authorized local credentials; do not put them in screenshots or documentation.
- Capture the browser viewport only after data has loaded and the page is free of transient error banners.
- Check every image for visible credentials, tokens, personal identifiers, connection strings, or local filesystem paths before saving it.

## Evidence set

| Filename | Section | Evidence |
| --- | --- | --- |
| 01-login.png | Authentication | Branded sign-in page |
| 02-dashboard.png | Authentication | Authenticated dashboard and monitoring summary |
| 03-district-analytics.png | Analytics | District analytics |
| 04-demographics.png | Analytics | Age, gender, and residence analysis |
| 05-history.png | Analytics | Historical trend analysis |
| 06-predictions.png | Analytics | Prediction results and selected model |
| 07-alerts-warnings.png | Early-warning monitoring | Alerts and warnings |
| 08-ai-assistant.png | AI integration | AI assistant interface and aggregate evidence workflow |
| 09-administration.png | Role-based security | Administration workspace |
| 10-thresholds.png | Early-warning monitoring | Monitoring thresholds |
| 11-audit-history.png | Data loading and audit | Audit history |
| 12-analyst-dashboard.png | Role-based security | Analyst dashboard |
| 13-officer-dashboard.png | Role-based security | District officer dashboard |
| 14-officer-alerts.png | Role-based security | Officer-scoped alerts |
| 15-rwanda-map.png | Analytics | Rwanda district map |
| 16-ai-generated.png | AI integration | Qwen-generated response example |
| 17-data-loading.png | Data loading and audit | Data loading history |
| 18-analyst-alerts.png | Role-based security | Analyst alerts |
| 19-ai-scope-restriction.png | Role-based security / AI integration | Restricted-scope response |

All paths below are relative to this document and point to the captured files in docs/screenshots/.

## Authentication

![HEHE N'UBUSINZI sign-in page](screenshots/01-login.png)

![Authenticated dashboard](screenshots/02-dashboard.png)

## Analytics

![District analytics](screenshots/03-district-analytics.png)

![Demographics analytics](screenshots/04-demographics.png)

![Historical analysis](screenshots/05-history.png)

![Prediction analysis](screenshots/06-predictions.png)

![Rwanda district map](screenshots/15-rwanda-map.png)

## Early-warning monitoring

![Alerts and warnings](screenshots/07-alerts-warnings.png)

![Monitoring thresholds](screenshots/10-thresholds.png)

## Role-based security

![Administration workspace](screenshots/09-administration.png)

![Analyst dashboard](screenshots/12-analyst-dashboard.png)

![Officer dashboard](screenshots/13-officer-dashboard.png)

![Officer alerts](screenshots/14-officer-alerts.png)

![Analyst alerts](screenshots/18-analyst-alerts.png)

![AI scope restriction](screenshots/19-ai-scope-restriction.png)

## Data loading and audit

![Audit history](screenshots/11-audit-history.png)

![Data loading history](screenshots/17-data-loading.png)

## AI integration

![AI assistant interface](screenshots/08-ai-assistant.png)

![Qwen-generated AI response](screenshots/16-ai-generated.png)

The assistant distinguishes **Database-generated** responses—deterministic answers or validated fallbacks from approved Oracle aggregate views—from **Qwen-generated** responses returned by local Ollama and accepted by the factual consistency validator. Qwen does not create SQL, access respondent-level records, or replace the database source of truth.

## Capture and privacy review

1. Sign in with an authorized local account and capture only the required page state.
2. Capture analytics pages after their charts and map finish loading.
3. Capture predictions and AI only with aggregate, non-sensitive content.
4. Capture administration and role-scoped pages only with the authorized role.
5. Review filenames, crop consistently, redact personal account identifiers where needed, and confirm that each image corresponds to a real local run.
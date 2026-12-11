# Phase 5 implementation notes

The Phase 5 API reads only from the approved Oracle statistical views. It does not create predictions, mutate alerts, or expose respondent-level records.

## Development-only limitations

- Login rate limiting is process-local in Flask memory. It is suitable for the single-instance university demonstration, but a multi-worker deployment should use a shared store or an upstream gateway.
- `COOKIE_SECURE=false` is retained for local HTTP development. Set it to `true` when serving through HTTPS.
- The default allowed origin is `http://localhost:5173`; set `ALLOWED_ORIGIN` for another trusted frontend origin.
- District percentages are explicitly unweighted sample percentages and are not official population prevalence estimates.

The login endpoint sets an HttpOnly session cookie and a separate SameSite CSRF cookie. State-changing logout requires the CSRF cookie value in `X-CSRF-Token` and still applies origin validation. Raw credentials and session tokens are not logged or persisted by the application.

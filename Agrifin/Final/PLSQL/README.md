# AgriFin PL/SQL

SQL scripts are grouped by their role:

- `schema/` — core AgriFin tables.
- `etl/` — raw WFP staging tables.
- `analytics/` — forecast persistence table.
- `ai_assistant/` — AI views, farmer-context schema, and read-only role/grants.
- `demo_data/` — synthetic development fixtures and row-count verification.

For a fresh development schema, apply the current schema objects in this order:

1. `schema/00-schema.sql`
2. `etl/01-wfp-raw-staging.sql`
3. `etl/02-wfp-markets-staging.sql`
4. `analytics/03-maize-predictions.sql`
5. `ai_assistant/04-ai-read-only-views.sql`
6. Optionally run `demo_data/06-demo-data.sql` to seed test records.
7. Have a DBA run `ai_assistant/07-ai-security.sql` when provisioning the
   dedicated read-only AI account and role.

`00-schema.sql` creates the core schema; do not rerun it against a populated
database. It already includes the farmer pseudonym and harvest-season objects.
`ai_assistant/05-ai-farmer-context.sql` is a migration for an older schema that
does not yet have those objects and the `HARVESTS.SEASON_CODE` column; review
the live schema before applying it, and apply it before `04-ai-read-only-views.sql`
when the migration is needed. Review all migration scripts before applying
them to a live schema.
`06-demo-data.sql` is for development/testing, affects only AgriFin tables,
and commits on success. Run it as a standalone script with no unrelated
uncommitted transaction.

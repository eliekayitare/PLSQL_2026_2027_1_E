# Execution order

1. Refresh the read-only inventory. A DBA must verify a recoverable Oracle backup and record the evidence before any DDL.
2. Review the continuation migration preflight. It preserves the live matching `SDMS_CUSTOMERS` table and stops if any planned table, sequence, constraint, or index name exists.
3. Read the [Oracle sales package blocker review](../14_DEPLOYMENT_AND_ROLLBACK/oracle_sales_blocker_review_2026-12-11.md) and [phase 1 reconciliation](../14_DEPLOYMENT_AND_ROLLBACK/phase1_reconciliation_2026-12-11.md). The corrected master intentionally leaves the invalid, specification-less `PKG_SDMS_SALES` body untouched, installs the nine base operational tables, then applies the additive frontend-fields v2 migration for categories and customer/product fields before packages and reports.
4. Do not run `install_sdms_plsql.sql` until the backup is verified. Its typed confirmation is an operator gate, not independent proof of a backup.
5. The existing sales body remains blocked. Do not drop or replace it. If retaining the package name, obtain explicit user authorization for removing the preserved orphan body after backup verification; then compile and test the approved sales spec/body as a separate reviewed action.
6. Stop on any SQL error. Oracle commits DDL independently; after partial failure, do not restart the continuation. Use the recovery guide to classify every object.
7. Run non-mutating validation separately. Package tests require an approved isolated test schema and controlled fixtures; do not run them against live business data.
8. Review `USER_OBJECTS`, `USER_ERRORS`, constraints, indexes, sequences, and triggers using `verify_installation.sql`.

Only `install_independent_foundation.sql` has been executed in the current live schema. The operational continuation has not been run because backup status could not be verified. The corrected master no longer treats the sales body as a reason to block unrelated schema, membership, discount, and reporting installation; it deliberately does not repair that body.
# Historical SDMS design execution order

> This file documents the earlier `SDMS_*` operational schema. Do not use it to deploy the live application. Current production objects are `APP_*`; use [the APP deployment master](install_app_plsql.sql) and [its README](../17_APP_PLSQL/00_README.md).


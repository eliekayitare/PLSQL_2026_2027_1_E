# Test results

Run date: 2026-12-11, Africa/Johannesburg. Database target: Oracle 21c XE / `XEPDB1`, current schema `SMARTDISCOUNT`.

## Executed

- Compiled `FN_COMPLETED_MEMBERSHIP_MONTHS`, `FN_CALCULATE_DISCOUNT_AMOUNT`, `FN_CALCULATE_FINAL_TOTAL`, `FN_APPROVED_MEMBERSHIP_RATE`, `PR_VALIDATE_STAGING_DATA`, and `PKG_SDMS_STAGING` specification/body through Oracle Thin. `USER_ERRORS` had no rows for these objects.
- Verified month-end boundaries: 2023-01-31 → 2023-02-28 = 1 month; 2024-01-30 → 2024-02-27 = 0; 2024-01-30 → 2024-02-29 = 1; future membership start = 0; 2024-02-29 → 2025-02-27 = 11.
- Verified rates at both boundaries of 0–5, 6–11, 12–23, 24–35, and 36+ months, including 600 and 1,200 months: 0%, 1%, 2%, 3%, and 4% respectively.
- Verified 4% of 123.45 rounds to 4.94; final total is 118.51; 101% discount input raises ORA-20003.
- Executed the read-only staging validation procedure against all eight live staging tables. All 22 issue metrics returned 0 (null/invalid values, unknown references, and negative quantity/value checks). This scanned the large causal and transaction staging tables. No staging data changed.
- Read staging row estimates from Oracle metadata: 30, 7,208, 36,786,524, 124,548, 2,318, 801, 92,353, and 2,595,732 rows for the eight named tables respectively.
- Refreshed object inventory found an invalid `PKG_SDMS_SALES` package body without a specification. `USER_ERRORS` reports PLS-00201 and PLS-00304. Its source was preserved in a dated SQL archive. No replacement or removal was attempted. Dependency, synonym, and grant inspection found no schema-visible dependents. Backup status remains unverified because the account cannot access the RMAN views. See the [blocker review](../14_DEPLOYMENT_AND_ROLLBACK/oracle_sales_blocker_review_2026-12-11.md).
- `npm.cmd run build` succeeded with the existing Vite large-chunk warning. `npm.cmd run test:roles` passed all 9 tests.
- Express started and `/api/health` reported Oracle connected. Authenticated route probes from the previous diagnostic are recorded in `docs/SDMS_FINAL_COMPLETION_DIAGNOSTICS.md`.

## Not executed

- The continuation DDL and dependent membership, discount, sales, and reporting packages have not been run or compiled. The connection cannot query the normal RMAN backup view (`ORA-00942`), and the required verified backup is therefore not established. The corrected installer allows non-sales operational work to proceed after backup verification while leaving the orphan sales body untouched. Exact live customer lineage delta and prepared installer changes are in the [phase 1 reconciliation](../14_DEPLOYMENT_AND_ROLLBACK/phase1_reconciliation_2026-12-11.md). SQL*Plus authentication also failed with ORA-12638; Oracle Thin remains available.
- No staging cleanup was run. No customer, membership, product price, shop catalogue entry, discount override, or sale was created.
- End-to-end operational package tests require the continuation schema and an isolated test clone. They are not represented as passing.

## Local application verification — final implementation follow-up

- Mock-data suite: 10/10 passed, including product create/edit and field persistence, product completeness/uniqueness, country-matched possible international phone numbers, customer contact fields, CRUD persistence, sales math, and stock decrement.
- Role suite: 9/9 passed. Chatbot suite: 10/10 passed. Electron lifecycle suite: 2/2 passed.
- Electron responsive suite: 139 role/page/viewport states passed at 1440x900, 1280x720, 1024x768, 800x600, and 390x844. The offscreen Electron renderer emitted its development Content Security Policy warning.
- Production Vite build passed. The existing large JavaScript chunk warning remains. `server/index.cjs` and `server/mockStore.cjs` passed `node --check`.
- Combined Node suite: 31/31 tests passed.
- Product/customer/category Oracle CRUD, migration/import repeatability, Oracle sale/stock/receipt workflows, Oracle PDF/report totals, and packaged installer startup remain untested because the required operational objects have not been installed. No Oracle writes were run in this follow-up.

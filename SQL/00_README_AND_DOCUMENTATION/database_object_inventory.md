# Database object inventory

> **Historical snapshot dated 2026-12-11.** It predates the APP migration and current APP PL/SQL deployment. Use `docs/SDMS_FINAL_PLSQL_IMPLEMENTATION_REPORT.md` and `SQL/17_APP_PLSQL/12_verify_app_plsql.sql` for current application objects.

Refreshed from `SMARTDISCOUNT` on Oracle 21c XE / `XEPDB1` on 2026-12-11. Counts below are direct read-only results or dictionary metadata. No passwords, account names, customer details, or source transaction values are recorded.

## Live tables and data boundaries

The schema currently has 25 tables: the 24 tables from the 2026-12-10 project inventory plus `SDMS_CUSTOMERS`. Relevant refreshed counts: `SDMS_PRODUCTS` 92,353; `SDMS_HOUSEHOLDS` 2,500; `SDMS_CUSTOMERS` 5,943. The customers table is the existing operational table and is not recreated. The source/staging counts from the immediately prior verified inventory remain the latest available for the other large tables: `SDMS_BASKETS` 276,484; `SDMS_BASKET_LINES` 2,595,732; `SDMS_CAUSAL_PROMOTIONS` 34,600,000; `STG_CAUSAL_DATA` 36,786,524; `STG_TRANSACTION_DATA` 2,595,732.

Existing historical/imported entities: `SDMS_BASKETS`, `SDMS_BASKET_LINES`, `SDMS_CAMPAIGNS`, `SDMS_CAMPAIGN_HOUSEHOLDS`, `SDMS_CAUSAL_PROMOTIONS`, `SDMS_CAUSAL_PROMOTIONS_BKP`, `SDMS_COUPONS`, `SDMS_COUPON_PRODUCTS`, `SDMS_COUPON_REDEMPTIONS`, `SDMS_HOUSEHOLDS`, `SDMS_PRODUCTS`, `SDMS_STORES`, `SDMS_ZERO_LINES_BACKUP`.

Existing application entities: `SDMS_CUSTOMERS`, `SDMS_ROLES`, `SDMS_SHOPS`, `SDMS_USERS`.

Existing staging entities: `STG_CAMPAIGN_DESC`, `STG_CAMPAIGN_TABLE`, `STG_CAUSAL_DATA`, `STG_COUPON`, `STG_COUPON_REDEMPT`, `STG_HH_DEMOGRAPHIC`, `STG_PRODUCT`, `STG_TRANSACTION_DATA`.

## Operational object status

| Object | Live status | Action |
|---|---|---|
| `SDMS_CUSTOMERS` | Exists; exact approved columns, PK/status check, name/phone indexes, and sequence verified | Preserve; used by continuation FKs |
| `SDMS_MEMBERSHIPS` | Missing | Continuation creates once |
| `SDMS_PRODUCT_CATALOG` | Missing | Continuation creates once; no prices or shop mappings are seeded |
| `SDMS_DISCOUNT_RULE_SETS` | Missing | Continuation creates once |
| `SDMS_DISCOUNT_RULES` | Missing | Continuation creates once and inserts the approved global five tiers |
| `SDMS_DISCOUNT_RULE_EXCLUSIONS` | Missing | Continuation creates once |
| `SDMS_SALES` | Missing | Continuation creates once |
| `SDMS_SALE_DETAILS` | Missing | Continuation creates once |
| `SDMS_AUDIT_LOG` | Missing | Continuation creates once |
| `SDMS_SYSTEM_SETTINGS` | Missing | Continuation creates once with the approved currency and lock settings |
| Notification tables | Missing | Not part of the current approved schema |

## Existing database objects

The refreshed live dictionary has 68 objects: 25 tables, 30 indexes, 5 sequences, 4 functions, 1 procedure, 1 package specification, and 2 package bodies. One package body, `PKG_SDMS_SALES`, is `INVALID` and has no package specification; `USER_ERRORS` reports PLS-00201 and PLS-00304. `USER_SOURCE` was preserved to [the dated archive](../14_DEPLOYMENT_AND_ROLLBACK/PKG_SDMS_SALES_existing_body_2026-12-11.sql). No schema-visible dependencies, synonyms, or grants were found. Its orphan body will remain untouched. The corrected installer preflights new schema/package names and installs the operational schema, membership, discount, and reporting components without compiling/replacing sales. The other existing independent objects are valid: four standalone functions, the staging validator procedure, and the staging package specification/body. There are no operational triggers. See the [blocker review](../14_DEPLOYMENT_AND_ROLLBACK/oracle_sales_blocker_review_2026-12-11.md) and [phase 1 reconciliation](../14_DEPLOYMENT_AND_ROLLBACK/phase1_reconciliation_2026-12-11.md) for backup status and exact follow-up steps.

The 5 existing sequences include identity backing sequences, `SEQ_CAUSAL_PROMOTION_ID`, and `SEQ_SDMS_CUSTOMERS`. The continuation defines the remaining seven named operational sequences and checks their names before DDL.

## Complete live column and constraint detail

Use `SQL/14_DEPLOYMENT_AND_ROLLBACK/verify_installation.sql` and the source `docs/ORACLE_DATABASE_INVENTORY.md` for column/constraint/index detail. The source inventory is a 2026-12-10 snapshot; this document records the live reconciliation delta on 2026-12-11.

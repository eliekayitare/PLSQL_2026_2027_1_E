# SDMS Oracle SQL and PL/SQL submission

> **Current operational database:** the app uses the completed 18-table `APP_*` schema. Follow [the APP PL/SQL deployment guide](../17_APP_PLSQL/00_README.md) and run [the current APP deployment master](install_app_plsql.sql). This legacy SDMS continuation documentation below records an earlier design and is not a production install procedure. The old installer path is now blocked and its original source is archived under `SQL/99_ARCHIVE`.

This folder contains the executable Oracle database layer for SDMS and documents the boundary between existing historical data and new operational records.

## Current live-schema reconciliation

The refreshed inventory found the existing `SDMS_CUSTOMERS` table, `SEQ_SDMS_CUSTOMERS`, its approved constraints, and its indexes. The table definition matches the approved design and is preserved. The other nine operational tables are absent. Historical product, household, basket, store, and staging tables remain untouched.

The independent functions and read-only staging procedures in `install_independent_foundation.sql` have been compiled in SMARTDISCOUNT using the application's Oracle Thin driver. SQL*Plus authentication from this Windows session returned `ORA-12638`; Oracle Thin worked. A live validation scan reported zero issue counts for the 8 staging tables. The operational migration is prepared but not run because this session cannot verify a recoverable Oracle backup. The invalid, specification-less `PKG_SDMS_SALES` body remains untouched. The corrected master installer does not let that orphan block independent operational schema, membership, discount, and reporting installation, and it does not compile or replace the sales package.

## Install

1. Read `execution_order.md`, `database_object_inventory.md`, `rollback_guide.md`, and the dated phase 1 reconciliation.
2. Have a DBA verify a recoverable backup; backup status is currently unverified because the application schema account cannot query the RMAN/database views.
3. Only after verification, open `install_sdms_plsql.sql` in SQL Developer and choose **Run Script (F5)**. The typed confirmation is not itself backup evidence.
4. On any error, stop and use the recovery guide. Oracle commits DDL per statement; never blindly rerun the initial continuation.
5. `PKG_SDMS_SALES` is deliberately excluded and remains blocked pending separate explicit authorization to remove its preserved orphan body. Do not drop or replace it as part of this installer.
6. Run non-mutating validation appropriate to the target schema. `test_operational_packages.sql` is for an isolated test clone only.

## Contents

Folders `01`–`14` hold the continuation schema, sequences, standalone functions, procedures, package specifications/bodies, trigger policy, cursor implementations, discount/membership rules, staging validation, reports, tests, and deployment/recovery guidance. Notifications are omitted because they are not part of the approved operational schema currently in this project.

Staging cleanup is intentionally gated out: the live schema has no durable import-verification ledger. Validation and count reconciliation are provided; no cleanup statement is part of installation.

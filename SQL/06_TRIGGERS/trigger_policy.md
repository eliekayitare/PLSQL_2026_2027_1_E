# Trigger policy

No operational trigger is installed by this project at this stage. The approved operational design makes `PKG_SDMS_MEMBERSHIP`, `PKG_SDMS_DISCOUNT`, and `PKG_SDMS_SALES` the authoritative audited write paths. Duplicating their audit writes with row triggers would create duplicate events. `CREATED_AT` columns have table defaults, and package update procedures set `UPDATED_AT` explicitly. Imported and staging tables receive no triggers.

After a separate decision to permit direct owner-side DML on operational rows, review a single audit strategy before introducing triggers. Do not combine trigger audit with package audit for the same operation.

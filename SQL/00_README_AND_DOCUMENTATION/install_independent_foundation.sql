-- Safe objects with no dependency on the missing operational tables.
-- This file may be executed before the operational continuation migration.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
@@../03_FUNCTIONS/fn_completed_membership_months.sql
@@../03_FUNCTIONS/fn_calculate_discount_amount.sql
@@../03_FUNCTIONS/fn_calculate_final_total.sql
@@../03_FUNCTIONS/fn_approved_membership_rate.sql
@@../11_STAGING_AND_DATA_CLEANUP/pr_validate_staging_data.sql
@@../11_STAGING_AND_DATA_CLEANUP/pkg_sdms_staging_spec.sql
@@../11_STAGING_AND_DATA_CLEANUP/pkg_sdms_staging_body.sql
PROMPT Independent SDMS foundation functions compiled.

-- Step 6F (part A): prepare the final tables for survey loading.
-- Run once as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

-- Preserve the sampling information extracted from the original survey.
ALTER TABLE respondents ADD (
    cluster_id NUMBER,
    stratum_id NUMBER
);

-- Valid day counts and special survey codes.
ALTER TABLE alcohol_responses ADD CONSTRAINT ck_rw_frequency_code
    CHECK (drinking_frequency IN (95, 96) OR
           (drinking_frequency BETWEEN 0 AND 31 AND
            drinking_frequency = TRUNC(drinking_frequency)));

-- Code 0 means less than one drink; code 40 means 40 or more.
-- NULL is permitted for skipped questions.
ALTER TABLE alcohol_responses ADD CONSTRAINT ck_rw_quantity_code
    CHECK (drinking_quantity BETWEEN 0 AND 40 AND
           drinking_quantity = TRUNC(drinking_quantity));

-- An informational note preserves the meaning of special values.
ALTER TABLE alcohol_responses ADD (
    quality_note VARCHAR2(250)
);

SELECT table_name, column_name, data_type
FROM user_tab_columns
WHERE (table_name = 'RESPONDENTS' AND column_name IN ('CLUSTER_ID', 'STRATUM_ID'))
   OR (table_name = 'ALCOHOL_RESPONSES' AND column_name = 'QUALITY_NOTE')
ORDER BY table_name, column_name;

SELECT constraint_name, status, validated
FROM user_constraints
WHERE constraint_name IN ('CK_RW_FREQUENCY_CODE', 'CK_RW_QUANTITY_CODE')
ORDER BY constraint_name;

SELECT COUNT(*) AS total_tables FROM user_tables;

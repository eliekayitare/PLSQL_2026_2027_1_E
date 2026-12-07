-- Step 6D, part C: permanent staging tables.
-- Run once as HEHE_RW_PROJECT using F5.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SET SERVEROUTPUT ON

BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

-- Copy the external table structure, but not its data.
-- All original fields remain text for later validation.
CREATE TABLE stg_rw_survey AS
SELECT * FROM ext_rw_survey WHERE 1 = 0;

CREATE TABLE stg_rw_history AS
SELECT * FROM ext_rw_history WHERE 1 = 0;

-- Copy the raw records into permanent Oracle tables.
INSERT INTO stg_rw_survey SELECT * FROM ext_rw_survey;
INSERT INTO stg_rw_history SELECT * FROM ext_rw_history;

-- Verify the expected counts before committing the inserts.
DECLARE
    v_survey_rows NUMBER;
    v_history_rows NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_survey_rows FROM stg_rw_survey;
    SELECT COUNT(*) INTO v_history_rows FROM stg_rw_history;

    IF v_survey_rows <> 20831 OR v_history_rows <> 25 THEN
        RAISE_APPLICATION_ERROR(-20002, 'Unexpected staging row count.');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Staging row counts verified.');
END;
/
COMMIT;

SELECT COUNT(*) AS survey_rows FROM stg_rw_survey;
SELECT COUNT(*) AS history_rows FROM stg_rw_history;
SELECT gender, COUNT(*) AS total_rows
FROM stg_rw_survey
GROUP BY gender
ORDER BY gender;
SELECT COUNT(*) AS total_tables FROM user_tables;

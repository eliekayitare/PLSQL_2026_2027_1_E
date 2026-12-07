-- Run as HEHE_RW_PROJECT using F5 after 11a compiles.
-- Enter the NEW admin password locally. Do not save it in this file.
SET SERVEROUTPUT ON
SET ECHO OFF
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
ACCEPT admin_pw CHAR PROMPT 'Current admin password: ' HIDE
DECLARE
    v_respondents NUMBER;
    v_responses NUMBER;
    v_history NUMBER;
    v_runs NUMBER;
    v_success NUMBER;
BEGIN
    pkg_rw_security.login('admin', '&admin_pw');
    pkg_rw_security.check_role('ADMIN');
    LOCK TABLE respondents IN EXCLUSIVE MODE;
    LOCK TABLE alcohol_responses IN EXCLUSIVE MODE;
    LOCK TABLE alcohol_history IN EXCLUSIVE MODE;
    SELECT COUNT(*) INTO v_respondents FROM respondents;
    SELECT COUNT(*) INTO v_responses FROM alcohol_responses;
    SELECT COUNT(*) INTO v_history FROM alcohol_history;
    SELECT COUNT(*) INTO v_runs FROM load_runs;
    SELECT COUNT(*) INTO v_success FROM load_runs
    WHERE status = 'SUCCESS' AND rejected_rows = 0
      AND total_rows = loaded_rows
      AND ((source_name = 'NISR RDHS 2025' AND loaded_rows = 20831)
        OR (source_name = 'WHO alcohol history Rwanda' AND loaded_rows = 25));
    IF v_respondents = 0 AND v_responses = 0 AND v_history = 0 AND v_runs = 0 THEN
        DBMS_OUTPUT.PUT_LINE('=== Survey import ===');
        pkg_rw_loading.load_survey;
        DBMS_OUTPUT.PUT_LINE('=== History import ===');
        pkg_rw_loading.load_history;
        DBMS_OUTPUT.PUT_LINE('Both imports completed.');
    ELSIF v_respondents = 20831 AND v_responses = 20831 AND v_history = 25
          AND v_runs = 2 AND v_success = 2 THEN
        DBMS_OUTPUT.PUT_LINE('Existing imports detected. No records inserted.');
    ELSE
        RAISE_APPLICATION_ERROR(-20121, 'Unexpected load state. Verify existing data before importing.');
    END IF;
    pkg_rw_security.logout;
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pkg_rw_security.logout;
        RAISE;
END;
/
UNDEFINE admin_pw

SELECT 'RESPONDENTS' AS table_name, COUNT(*) AS total_rows FROM respondents
UNION ALL
SELECT 'ALCOHOL_RESPONSES', COUNT(*) FROM alcohol_responses
UNION ALL
SELECT 'ALCOHOL_HISTORY', COUNT(*) FROM alcohol_history;

SELECT source_name, total_rows, loaded_rows, rejected_rows, flagged_rows, status
FROM load_runs ORDER BY load_id;

SELECT consumption_status, COUNT(*) AS total_rows
FROM alcohol_responses GROUP BY consumption_status ORDER BY consumption_status;

-- Report rejection reasons without exposing respondent records.
SELECT rejection_reason, COUNT(*) AS total_rows
FROM rejected_rows GROUP BY rejection_reason ORDER BY rejection_reason;

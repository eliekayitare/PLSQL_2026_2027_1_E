-- Verify the initial import without changing any data.
-- Run as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/
DECLARE
    v_count NUMBER;
    PROCEDURE check_count(p_name VARCHAR2, p_actual NUMBER, p_expected NUMBER) IS
    BEGIN
        IF p_actual <> p_expected THEN
            RAISE_APPLICATION_ERROR(-20120, p_name || ': expected ' || p_expected || ', found ' || p_actual);
        END IF;
        DBMS_OUTPUT.PUT_LINE('PASS: ' || p_name || ' = ' || p_actual);
    END;
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
    SELECT COUNT(*) INTO v_count FROM respondents;
    check_count('Respondents', v_count, 20831);
    SELECT COUNT(*) INTO v_count FROM alcohol_responses;
    check_count('Alcohol responses', v_count, 20831);
    SELECT COUNT(*) INTO v_count FROM alcohol_history;
    check_count('Historical observations', v_count, 25);
    SELECT COUNT(*) INTO v_count FROM respondents r
    WHERE NOT EXISTS (SELECT 1 FROM alcohol_responses a WHERE a.respondent_id = r.respondent_id);
    check_count('Respondents without response', v_count, 0);
    SELECT COUNT(*) INTO v_count FROM alcohol_responses
    WHERE consumption_status IS NULL OR consumption_status <> CASE
        WHEN drinking_frequency = 96 THEN 'NEVER'
        WHEN drinking_frequency = 0 THEN 'FORMER'
        ELSE 'PAST_MONTH' END;
    check_count('Incorrect consumption status', v_count, 0);
    SELECT COUNT(*) INTO v_count FROM alcohol_responses
    WHERE (drinking_frequency IN (0,96) AND drinking_quantity IS NOT NULL)
       OR (drinking_frequency NOT IN (0,96) AND drinking_quantity IS NULL);
    check_count('Incorrect quantity skip pattern', v_count, 0);
    SELECT COUNT(*) INTO v_count FROM alcohol_responses WHERE quality_note IS NOT NULL;
    check_count('Records with quality notes', v_count, 345);
    SELECT COUNT(*) INTO v_count FROM rejected_rows;
    check_count('Rejected records', v_count, 0);
    SELECT COUNT(*) INTO v_count FROM load_runs WHERE status = 'SUCCESS' AND total_rows = loaded_rows + rejected_rows;
    check_count('Reconciled successful loads', v_count, 2);
    SELECT COUNT(DISTINCT district_id) INTO v_count FROM respondents;
    check_count('Districts represented', v_count, 30);
    DBMS_OUTPUT.PUT_LINE('All 10 verification checks passed.');
END;
/
SELECT consumption_status, COUNT(*) AS total_rows
FROM alcohol_responses GROUP BY consumption_status ORDER BY consumption_status;
SELECT gender, MIN(age) AS min_age, MAX(age) AS max_age, COUNT(*) AS total_rows
FROM respondents GROUP BY gender ORDER BY gender;
SELECT MIN(observation_year) AS first_year, MAX(observation_year) AS last_year
FROM alcohol_history;

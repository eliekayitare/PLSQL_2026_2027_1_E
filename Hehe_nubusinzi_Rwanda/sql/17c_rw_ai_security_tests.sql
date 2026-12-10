-- Run as HEHE_RW_AI in XEPDB1 using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

BEGIN
    IF USER <> 'HEHE_RW_AI' OR SYS_CONTEXT('USERENV', 'CON_NAME') <> 'XEPDB1' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW_AI in XEPDB1.');
    END IF;
END;
/

DECLARE
    v_count NUMBER;
    v_pass NUMBER := 0;

    PROCEDURE allowed_read(p_view VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM HEHE_RW.' || p_view
            INTO v_count;
        v_pass := v_pass + 1;
        DBMS_OUTPUT.PUT_LINE('PASS: Read ' || p_view || ' (' || v_count || ' rows)');
    END;

    PROCEDURE denied(p_test VARCHAR2, p_sql VARCHAR2,
                     p_read BOOLEAN DEFAULT FALSE) IS
    BEGIN
        IF p_read THEN
            EXECUTE IMMEDIATE p_sql INTO v_count;
        ELSE
            EXECUTE IMMEDIATE p_sql;
        END IF;
        RAISE_APPLICATION_ERROR(-20999, 'Unexpected access: ' || p_test);
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-942, -1031, -42399, -1732) THEN
                v_pass := v_pass + 1;
                DBMS_OUTPUT.PUT_LINE('PASS: ' || p_test || ' denied');
            ELSE
                RAISE;
            END IF;
    END;
BEGIN
    allowed_read('VW_RW_DISTRICT_STATS');
    allowed_read('VW_RW_AGE_STATS');
    allowed_read('VW_RW_GENDER_STATS');
    allowed_read('VW_RW_RESIDENCE_STATS');
    allowed_read('VW_RW_HISTORY_STATS');
    allowed_read('VW_RW_WEIGHTED_STATS');
    allowed_read('VW_RW_AI_FORECASTS');
    allowed_read('VW_RW_AI_ALERT_SUMMARY');

    denied('Private respondents', 'SELECT COUNT(*) FROM HEHE_RW.RESPONDENTS', TRUE);
    denied('User credentials', 'SELECT COUNT(*) FROM HEHE_RW.APP_USERS', TRUE);
    denied('Raw staging data', 'SELECT COUNT(*) FROM HEHE_RW.STG_RW_SURVEY', TRUE);

    -- No rows are targeted, even if a permission was accidentally granted.
    denied('Insert', 'INSERT INTO HEHE_RW.ALERTS SELECT * FROM HEHE_RW.ALERTS WHERE 1=0');
    denied('Update', 'UPDATE HEHE_RW.ALERTS SET status = ''OPEN'' WHERE 1=0');
    denied('Delete', 'DELETE FROM HEHE_RW.ALERTS WHERE 1=0');
    denied('Update approved view', 'UPDATE HEHE_RW.VW_RW_HISTORY_STATS SET consumption_value = 0 WHERE 1=0');

    -- A harmless package call checks that package execution is not granted.
    BEGIN
        EXECUTE IMMEDIATE 'BEGIN HEHE_RW.PKG_RW_SECURITY.LOGOUT; END;';
        RAISE_APPLICATION_ERROR(-20999, 'Unexpected package execution access');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE IN (-1031, -6550) THEN
                v_pass := v_pass + 1;
                DBMS_OUTPUT.PUT_LINE('PASS: Security package execution denied');
            ELSE
                RAISE;
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('AI security tests passed: ' || v_pass || '/16');
    ROLLBACK;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/

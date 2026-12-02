-- VisitRwanda Intelligence
-- Check how many records are in each project table

SET SERVEROUTPUT ON;

DECLARE
    v_count NUMBER;
BEGIN
    FOR r IN (
        SELECT table_name
        FROM user_tables
        ORDER BY table_name
    )
    LOOP
        EXECUTE IMMEDIATE
            'SELECT COUNT(*) FROM ' || r.table_name
        INTO v_count;

        DBMS_OUTPUT.PUT_LINE(
            RPAD(r.table_name, 35) || v_count || ' rows'
        );
    END LOOP;
END;
/
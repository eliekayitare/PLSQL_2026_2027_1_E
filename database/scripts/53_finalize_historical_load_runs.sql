SET SERVEROUTPUT ON;

DECLARE
    v_stage_total NUMBER;
    v_accepted    NUMBER;
    v_rejected    NUMBER;
    v_unclassified NUMBER;

BEGIN
    FOR r IN (
        SELECT LOAD_RUN_ID, SOURCE_YEAR, TOTAL_ROWS
        FROM DATA_LOAD_RUNS
        WHERE LOAD_RUN_ID IN (1, 2)
        ORDER BY LOAD_RUN_ID
    )
    LOOP

        SELECT
            COUNT(*),
            SUM(CASE WHEN VALIDATION_STATUS = 'ACCEPTED'
                     THEN 1 ELSE 0 END),
            SUM(CASE WHEN VALIDATION_STATUS = 'REJECTED'
                     THEN 1 ELSE 0 END),
            SUM(CASE WHEN VALIDATION_STATUS IN
                         ('ACCEPTED', 'REJECTED')
                     THEN 0 ELSE 1 END)
        INTO
            v_stage_total,
            v_accepted,
            v_rejected,
            v_unclassified
        FROM STG_PRICE_OBSERVATIONS
        WHERE LOAD_RUN_ID = r.LOAD_RUN_ID;

        IF v_stage_total = r.TOTAL_ROWS
           AND v_unclassified = 0
           AND v_accepted + v_rejected = v_stage_total
        THEN

            UPDATE DATA_LOAD_RUNS
            SET
                STATUS = 'COMPLETED',
                ACCEPTED_ROWS = v_accepted,
                REJECTED_ROWS = v_rejected,
                LOAD_COMPLETED_AT = SYSTIMESTAMP
            WHERE LOAD_RUN_ID = r.LOAD_RUN_ID;

            DBMS_OUTPUT.PUT_LINE(
                'Load run ' || r.LOAD_RUN_ID ||
                ' (' || r.SOURCE_YEAR || ') completed.'
            );

            DBMS_OUTPUT.PUT_LINE(
                'Accepted: ' || v_accepted ||
                ', Rejected: ' || v_rejected
            );

        ELSE
            RAISE_APPLICATION_ERROR(
                -20001,
                'Load run ' || r.LOAD_RUN_ID ||
                ' failed verification. Metadata not updated.'
            );
        END IF;

    END LOOP;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'Historical load-run finalization completed.'
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE(
            'FINALIZATION FAILED: ' || SQLERRM
        );
        RAISE;
END;
/
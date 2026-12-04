
CREATE OR REPLACE TRIGGER TRG_AUDIT_EMPLOYMENT_CONTRACTS
AFTER INSERT OR UPDATE OR DELETE ON EMPLOYMENT_CONTRACTS
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10);
    v_record_id NUMBER;
    v_old_values CLOB;
    v_new_values CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.CONTRACT_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.CONTRACT_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.CONTRACT_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'APPLICATION_ID=' || NVL(TO_CHAR(:OLD.APPLICATION_ID), 'NULL') ||
            '; PARENT_ID=' || NVL(TO_CHAR(:OLD.PARENT_ID), 'NULL') ||
            '; NANNY_ID=' || NVL(TO_CHAR(:OLD.NANNY_ID), 'NULL') ||
            '; START_DATE=' || NVL(TO_CHAR(:OLD.START_DATE, 'YYYY-MM-DD'), 'NULL') ||
            '; END_DATE=' || NVL(TO_CHAR(:OLD.END_DATE, 'YYYY-MM-DD'), 'NULL') ||
            '; MONTHLY_SALARY=' || NVL(TO_CHAR(:OLD.MONTHLY_SALARY), 'NULL') ||
            '; PAYMENT_FREQUENCY=' || NVL(:OLD.PAYMENT_FREQUENCY, 'NULL') ||
            '; CONTRACT_STATUS=' || NVL(:OLD.CONTRACT_STATUS, 'NULL') ||
            '; CONTRACT_TERMS=' || NVL(:OLD.CONTRACT_TERMS, 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'APPLICATION_ID=' || NVL(TO_CHAR(:NEW.APPLICATION_ID), 'NULL') ||
            '; PARENT_ID=' || NVL(TO_CHAR(:NEW.PARENT_ID), 'NULL') ||
            '; NANNY_ID=' || NVL(TO_CHAR(:NEW.NANNY_ID), 'NULL') ||
            '; START_DATE=' || NVL(TO_CHAR(:NEW.START_DATE, 'YYYY-MM-DD'), 'NULL') ||
            '; END_DATE=' || NVL(TO_CHAR(:NEW.END_DATE, 'YYYY-MM-DD'), 'NULL') ||
            '; MONTHLY_SALARY=' || NVL(TO_CHAR(:NEW.MONTHLY_SALARY), 'NULL') ||
            '; PAYMENT_FREQUENCY=' || NVL(:NEW.PAYMENT_FREQUENCY, 'NULL') ||
            '; CONTRACT_STATUS=' || NVL(:NEW.CONTRACT_STATUS, 'NULL') ||
            '; CONTRACT_TERMS=' || NVL(:NEW.CONTRACT_TERMS, 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME,
        RECORD_ID,
        ACTION_TYPE,
        OLD_VALUES,
        NEW_VALUES,
        ACTOR_USER_ID,
        DB_SESSION_USER,
        CHANGED_AT
    )
    VALUES (
        'EMPLOYMENT_CONTRACTS',
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END;
/

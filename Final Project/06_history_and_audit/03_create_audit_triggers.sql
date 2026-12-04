
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 6: HISTORY AND AUDIT
-- FILE: 03_create_audit_triggers.sql
-- PURPOSE: Audit changes to the four main application tables.
-- ============================================================


-- ============================================================
-- 1. JOB_POSTINGS AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_JOB_POSTINGS
AFTER INSERT OR UPDATE OR DELETE ON JOB_POSTINGS
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10);
    v_record_id NUMBER;
    v_old_values CLOB;
    v_new_values CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.JOB_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.JOB_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.JOB_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'PARENT_ID=' || NVL(TO_CHAR(:OLD.PARENT_ID), 'NULL') ||
            '; JOB_TITLE=' || NVL(:OLD.JOB_TITLE, 'NULL') ||
            '; JOB_DESCRIPTION=' || NVL(:OLD.JOB_DESCRIPTION, 'NULL') ||
            '; WORK_TYPE=' || NVL(:OLD.WORK_TYPE, 'NULL') ||
            '; WORK_LOCATION=' || NVL(:OLD.WORK_LOCATION, 'NULL') ||
            '; SALARY_OFFER=' || NVL(TO_CHAR(:OLD.SALARY_OFFER), 'NULL') ||
            '; REQUIRED_EXPERIENCE=' || NVL(TO_CHAR(:OLD.REQUIRED_EXPERIENCE), 'NULL') ||
            '; JOB_STATUS=' || NVL(:OLD.JOB_STATUS, 'NULL') ||
            '; POSTED_AT=' || NVL(TO_CHAR(:OLD.POSTED_AT, 'YYYY-MM-DD HH24:MI:SS'), 'NULL') ||
            '; APPLICATION_DEADLINE=' || NVL(TO_CHAR(:OLD.APPLICATION_DEADLINE, 'YYYY-MM-DD HH24:MI:SS'), 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'PARENT_ID=' || NVL(TO_CHAR(:NEW.PARENT_ID), 'NULL') ||
            '; JOB_TITLE=' || NVL(:NEW.JOB_TITLE, 'NULL') ||
            '; JOB_DESCRIPTION=' || NVL(:NEW.JOB_DESCRIPTION, 'NULL') ||
            '; WORK_TYPE=' || NVL(:NEW.WORK_TYPE, 'NULL') ||
            '; WORK_LOCATION=' || NVL(:NEW.WORK_LOCATION, 'NULL') ||
            '; SALARY_OFFER=' || NVL(TO_CHAR(:NEW.SALARY_OFFER), 'NULL') ||
            '; REQUIRED_EXPERIENCE=' || NVL(TO_CHAR(:NEW.REQUIRED_EXPERIENCE), 'NULL') ||
            '; JOB_STATUS=' || NVL(:NEW.JOB_STATUS, 'NULL') ||
            '; POSTED_AT=' || NVL(TO_CHAR(:NEW.POSTED_AT, 'YYYY-MM-DD HH24:MI:SS'), 'NULL') ||
            '; APPLICATION_DEADLINE=' || NVL(TO_CHAR(:NEW.APPLICATION_DEADLINE, 'YYYY-MM-DD HH24:MI:SS'), 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID,
        DB_SESSION_USER, CHANGED_AT
    )
    VALUES (
        'JOB_POSTINGS', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END;
/


-- ============================================================
-- 2. APPLICATIONS AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_APPLICATIONS
AFTER INSERT OR UPDATE OR DELETE ON APPLICATIONS
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10);
    v_record_id NUMBER;
    v_old_values CLOB;
    v_new_values CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.APPLICATION_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.APPLICATION_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.APPLICATION_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'JOB_ID=' || NVL(TO_CHAR(:OLD.JOB_ID), 'NULL') ||
            '; NANNY_ID=' || NVL(TO_CHAR(:OLD.NANNY_ID), 'NULL') ||
            '; APPLICATION_DATE=' || NVL(TO_CHAR(:OLD.APPLICATION_DATE, 'YYYY-MM-DD HH24:MI:SS'), 'NULL') ||
            '; COVER_LETTER=' || NVL(:OLD.COVER_LETTER, 'NULL') ||
            '; PROPOSED_SALARY=' || NVL(TO_CHAR(:OLD.PROPOSED_SALARY), 'NULL') ||
            '; APPLICATION_STATUS=' || NVL(:OLD.APPLICATION_STATUS, 'NULL') ||
            '; PARENT_ID=' || NVL(TO_CHAR(:OLD.PARENT_ID), 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'JOB_ID=' || NVL(TO_CHAR(:NEW.JOB_ID), 'NULL') ||
            '; NANNY_ID=' || NVL(TO_CHAR(:NEW.NANNY_ID), 'NULL') ||
            '; APPLICATION_DATE=' || NVL(TO_CHAR(:NEW.APPLICATION_DATE, 'YYYY-MM-DD HH24:MI:SS'), 'NULL') ||
            '; COVER_LETTER=' || NVL(:NEW.COVER_LETTER, 'NULL') ||
            '; PROPOSED_SALARY=' || NVL(TO_CHAR(:NEW.PROPOSED_SALARY), 'NULL') ||
            '; APPLICATION_STATUS=' || NVL(:NEW.APPLICATION_STATUS, 'NULL') ||
            '; PARENT_ID=' || NVL(TO_CHAR(:NEW.PARENT_ID), 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID,
        DB_SESSION_USER, CHANGED_AT
    )
    VALUES (
        'APPLICATIONS', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END;
/


-- ============================================================
-- 3. EMPLOYMENT_CONTRACTS AUDIT TRIGGER
-- ============================================================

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
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID,
        DB_SESSION_USER, CHANGED_AT
    )
    VALUES (
        'EMPLOYMENT_CONTRACTS', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END;
/


-- ============================================================
-- 4. USERS AUDIT TRIGGER
-- Password hashes are deliberately excluded from audit history.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_USERS
AFTER INSERT OR UPDATE OR DELETE ON USERS
FOR EACH ROW
DECLARE
    v_action VARCHAR2(10);
    v_record_id NUMBER;
    v_old_values CLOB;
    v_new_values CLOB;
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.USER_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.USER_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.USER_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'FIRST_NAME=' || NVL(:OLD.FIRST_NAME, 'NULL') ||
            '; LAST_NAME=' || NVL(:OLD.LAST_NAME, 'NULL') ||
            '; EMAIL=' || NVL(:OLD.EMAIL, 'NULL') ||
            '; PHONE=' || NVL(:OLD.PHONE, 'NULL') ||
            '; USER_ROLE=' || NVL(:OLD.USER_ROLE, 'NULL') ||
            '; ACCOUNT_STATUS=' || NVL(:OLD.ACCOUNT_STATUS, 'NULL') ||
            '; CREATED_AT=' || NVL(TO_CHAR(:OLD.CREATED_AT, 'YYYY-MM-DD HH24:MI:SS'), 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'FIRST_NAME=' || NVL(:NEW.FIRST_NAME, 'NULL') ||
            '; LAST_NAME=' || NVL(:NEW.LAST_NAME, 'NULL') ||
            '; EMAIL=' || NVL(:NEW.EMAIL, 'NULL') ||
            '; PHONE=' || NVL(:NEW.PHONE, 'NULL') ||
            '; USER_ROLE=' || NVL(:NEW.USER_ROLE, 'NULL') ||
            '; ACCOUNT_STATUS=' || NVL(:NEW.ACCOUNT_STATUS, 'NULL') ||
            '; CREATED_AT=' || NVL(TO_CHAR(:NEW.CREATED_AT, 'YYYY-MM-DD HH24:MI:SS'), 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID,
        DB_SESSION_USER, CHANGED_AT
    )
    VALUES (
        'USERS', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER'),
        SYSTIMESTAMP
    );
END;
/


-- ============================================================
-- VERIFICATION: CHECK THE FOUR AUDIT TRIGGERS
-- ============================================================

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    STATUS,
    TRIGGERING_EVENT
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_AUDIT_JOB_POSTINGS',
    'TRG_AUDIT_APPLICATIONS',
    'TRG_AUDIT_EMPLOYMENT_CONTRACTS',
    'TRG_AUDIT_USERS'
)
ORDER BY TRIGGER_NAME;


-- Expected: no compilation errors.

SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME IN (
    'TRG_AUDIT_JOB_POSTINGS',
    'TRG_AUDIT_APPLICATIONS',
    'TRG_AUDIT_EMPLOYMENT_CONTRACTS',
    'TRG_AUDIT_USERS'
)
ORDER BY NAME, SEQUENCE;

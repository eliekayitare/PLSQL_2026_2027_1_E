
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 6: HISTORY AND AUDIT
-- FILE: 07_additional_audit_triggers.sql
-- PURPOSE: Audit six additional application tables.
-- ============================================================


-- ============================================================
-- 1. NANNIES AUDIT TRIGGER
-- Excludes national ID, date of birth and gender.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_NANNIES
AFTER INSERT OR UPDATE OR DELETE ON NANNIES
FOR EACH ROW
DECLARE
    v_old_values CLOB;
    v_new_values CLOB;
    v_record_id NUMBER;
    v_action VARCHAR2(10);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.NANNY_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.NANNY_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.NANNY_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'USER_ID=' || NVL(TO_CHAR(:OLD.USER_ID), 'NULL') ||
            '; YEARS_EXPERIENCE=' || NVL(TO_CHAR(:OLD.YEARS_EXPERIENCE), 'NULL') ||
            '; EDUCATION_LEVEL=' || NVL(:OLD.EDUCATION_LEVEL, 'NULL') ||
            '; BIOGRAPHY=' || NVL(:OLD.BIOGRAPHY, 'NULL') ||
            '; EXPECTED_SALARY=' || NVL(TO_CHAR(:OLD.EXPECTED_SALARY), 'NULL') ||
            '; DISTRICT=' || NVL(:OLD.DISTRICT, 'NULL') ||
            '; PROVINCE=' || NVL(:OLD.PROVINCE, 'NULL') ||
            '; PROFILE_STATUS=' || NVL(:OLD.PROFILE_STATUS, 'NULL') ||
            '; AVAILABILITY_STATUS=' || NVL(:OLD.AVAILABILITY_STATUS, 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'USER_ID=' || NVL(TO_CHAR(:NEW.USER_ID), 'NULL') ||
            '; YEARS_EXPERIENCE=' || NVL(TO_CHAR(:NEW.YEARS_EXPERIENCE), 'NULL') ||
            '; EDUCATION_LEVEL=' || NVL(:NEW.EDUCATION_LEVEL, 'NULL') ||
            '; BIOGRAPHY=' || NVL(:NEW.BIOGRAPHY, 'NULL') ||
            '; EXPECTED_SALARY=' || NVL(TO_CHAR(:NEW.EXPECTED_SALARY), 'NULL') ||
            '; DISTRICT=' || NVL(:NEW.DISTRICT, 'NULL') ||
            '; PROVINCE=' || NVL(:NEW.PROVINCE, 'NULL') ||
            '; PROFILE_STATUS=' || NVL(:NEW.PROFILE_STATUS, 'NULL') ||
            '; AVAILABILITY_STATUS=' || NVL(:NEW.AVAILABILITY_STATUS, 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID, DB_SESSION_USER
    )
    VALUES (
        'NANNIES', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 2. PARENTS AUDIT TRIGGER
-- Excludes address and other unnecessary personal details.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_PARENTS
AFTER INSERT OR UPDATE OR DELETE ON PARENTS
FOR EACH ROW
DECLARE
    v_old_values CLOB;
    v_new_values CLOB;
    v_record_id NUMBER;
    v_action VARCHAR2(10);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.PARENT_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.PARENT_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.PARENT_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'USER_ID=' || NVL(TO_CHAR(:OLD.USER_ID), 'NULL') ||
            '; DISTRICT=' || NVL(:OLD.DISTRICT, 'NULL') ||
            '; PROVINCE=' || NVL(:OLD.PROVINCE, 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'USER_ID=' || NVL(TO_CHAR(:NEW.USER_ID), 'NULL') ||
            '; DISTRICT=' || NVL(:NEW.DISTRICT, 'NULL') ||
            '; PROVINCE=' || NVL(:NEW.PROVINCE, 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID, DB_SESSION_USER
    )
    VALUES (
        'PARENTS', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 3. CHILDREN AUDIT TRIGGER
-- Does not store children's names, birth dates, gender,
-- or special-care notes.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_CHILDREN
AFTER INSERT OR UPDATE OR DELETE ON CHILDREN
FOR EACH ROW
DECLARE
    v_old_values CLOB;
    v_new_values CLOB;
    v_record_id NUMBER;
    v_action VARCHAR2(10);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.CHILD_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.CHILD_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.CHILD_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'PARENT_ID=' || NVL(TO_CHAR(:OLD.PARENT_ID), 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'PARENT_ID=' || NVL(TO_CHAR(:NEW.PARENT_ID), 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID, DB_SESSION_USER
    )
    VALUES (
        'CHILDREN', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 4. NANNY_SERVICES AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_NANNY_SERVICES
AFTER INSERT OR UPDATE OR DELETE ON NANNY_SERVICES
FOR EACH ROW
DECLARE
    v_old_values CLOB;
    v_new_values CLOB;
    v_record_id NUMBER;
    v_action VARCHAR2(10);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.NANNY_SERVICE_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.NANNY_SERVICE_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.NANNY_SERVICE_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'NANNY_ID=' || NVL(TO_CHAR(:OLD.NANNY_ID), 'NULL') ||
            '; SERVICE_ID=' || NVL(TO_CHAR(:OLD.SERVICE_ID), 'NULL') ||
            '; YEARS_EXPERIENCE=' || NVL(TO_CHAR(:OLD.YEARS_EXPERIENCE), 'NULL') ||
            '; SERVICE_DESCRIPTION=' || NVL(:OLD.SERVICE_DESCRIPTION, 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'NANNY_ID=' || NVL(TO_CHAR(:NEW.NANNY_ID), 'NULL') ||
            '; SERVICE_ID=' || NVL(TO_CHAR(:NEW.SERVICE_ID), 'NULL') ||
            '; YEARS_EXPERIENCE=' || NVL(TO_CHAR(:NEW.YEARS_EXPERIENCE), 'NULL') ||
            '; SERVICE_DESCRIPTION=' || NVL(:NEW.SERVICE_DESCRIPTION, 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID, DB_SESSION_USER
    )
    VALUES (
        'NANNY_SERVICES', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 5. SERVICES AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_SERVICES
AFTER INSERT OR UPDATE OR DELETE ON SERVICES
FOR EACH ROW
DECLARE
    v_old_values CLOB;
    v_new_values CLOB;
    v_record_id NUMBER;
    v_action VARCHAR2(10);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.SERVICE_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.SERVICE_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.SERVICE_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'SERVICE_NAME=' || NVL(:OLD.SERVICE_NAME, 'NULL') ||
            '; SERVICE_DESCRIPTION=' || NVL(:OLD.SERVICE_DESCRIPTION, 'NULL') ||
            '; SERVICE_STATUS=' || NVL(:OLD.SERVICE_STATUS, 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'SERVICE_NAME=' || NVL(:NEW.SERVICE_NAME, 'NULL') ||
            '; SERVICE_DESCRIPTION=' || NVL(:NEW.SERVICE_DESCRIPTION, 'NULL') ||
            '; SERVICE_STATUS=' || NVL(:NEW.SERVICE_STATUS, 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID, DB_SESSION_USER
    )
    VALUES (
        'SERVICES', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 6. REVIEWS AUDIT TRIGGER
-- Excludes free-text review comments to reduce personal data.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_REVIEWS
AFTER INSERT OR UPDATE OR DELETE ON REVIEWS
FOR EACH ROW
DECLARE
    v_old_values CLOB;
    v_new_values CLOB;
    v_record_id NUMBER;
    v_action VARCHAR2(10);
BEGIN
    IF INSERTING THEN
        v_action := 'INSERT';
        v_record_id := :NEW.REVIEW_ID;
    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.REVIEW_ID;
    ELSE
        v_action := 'DELETE';
        v_record_id := :OLD.REVIEW_ID;
    END IF;

    IF NOT INSERTING THEN
        v_old_values :=
            'CONTRACT_ID=' || NVL(TO_CHAR(:OLD.CONTRACT_ID), 'NULL') ||
            '; PARENT_ID=' || NVL(TO_CHAR(:OLD.PARENT_ID), 'NULL') ||
            '; NANNY_ID=' || NVL(TO_CHAR(:OLD.NANNY_ID), 'NULL') ||
            '; RATING=' || NVL(TO_CHAR(:OLD.RATING), 'NULL');
    END IF;

    IF NOT DELETING THEN
        v_new_values :=
            'CONTRACT_ID=' || NVL(TO_CHAR(:NEW.CONTRACT_ID), 'NULL') ||
            '; PARENT_ID=' || NVL(TO_CHAR(:NEW.PARENT_ID), 'NULL') ||
            '; NANNY_ID=' || NVL(TO_CHAR(:NEW.NANNY_ID), 'NULL') ||
            '; RATING=' || NVL(TO_CHAR(:NEW.RATING), 'NULL');
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME, RECORD_ID, ACTION_TYPE,
        OLD_VALUES, NEW_VALUES, ACTOR_USER_ID, DB_SESSION_USER
    )
    VALUES (
        'REVIEWS', v_record_id, v_action,
        v_old_values, v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- VERIFICATION 1: CHECK ALL SIX TRIGGERS
-- Expected: six rows, all ENABLED.
-- ============================================================

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    STATUS,
    TRIGGERING_EVENT
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_AUDIT_NANNIES',
    'TRG_AUDIT_PARENTS',
    'TRG_AUDIT_CHILDREN',
    'TRG_AUDIT_NANNY_SERVICES',
    'TRG_AUDIT_SERVICES',
    'TRG_AUDIT_REVIEWS'
)
ORDER BY TRIGGER_NAME;


-- ============================================================
-- VERIFICATION 2: CHECK COMPILATION ERRORS
-- Expected: no rows selected.
-- ============================================================

SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME IN (
    'TRG_AUDIT_NANNIES',
    'TRG_AUDIT_PARENTS',
    'TRG_AUDIT_CHILDREN',
    'TRG_AUDIT_NANNY_SERVICES',
    'TRG_AUDIT_SERVICES',
    'TRG_AUDIT_REVIEWS'
)
ORDER BY NAME, SEQUENCE;

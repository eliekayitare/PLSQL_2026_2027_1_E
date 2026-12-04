
-- ============================================================
-- NANNYCONNECT RWANDA
-- REQUIREMENT 6: HISTORY AND AUDIT
-- FILE: 07_additional_audit_triggers.sql
--
-- Creates six additional audit triggers for:
-- 1. NANNIES
-- 2. PARENTS
-- 3. CHILDREN
-- 4. NANNY_SERVICES
-- 5. SERVICES
-- 6. REVIEWS
--
-- All triggers record INSERT, UPDATE and DELETE actions.
-- ============================================================


-- ============================================================
-- 1. NANNIES AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_NANNIES
AFTER INSERT OR UPDATE OR DELETE
ON NANNIES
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

        v_new_values :=
            'USER_ID=' || :NEW.USER_ID ||
            '; YEARS_EXPERIENCE=' || :NEW.YEARS_EXPERIENCE ||
            '; EDUCATION_LEVEL=' || :NEW.EDUCATION_LEVEL ||
            '; BIOGRAPHY=' || :NEW.BIOGRAPHY ||
            '; EXPECTED_SALARY=' || :NEW.EXPECTED_SALARY ||
            '; DISTRICT=' || :NEW.DISTRICT ||
            '; PROVINCE=' || :NEW.PROVINCE ||
            '; PROFILE_STATUS=' || :NEW.PROFILE_STATUS ||
            '; AVAILABILITY_STATUS=' || :NEW.AVAILABILITY_STATUS;

    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.NANNY_ID;

        v_old_values :=
            'USER_ID=' || :OLD.USER_ID ||
            '; YEARS_EXPERIENCE=' || :OLD.YEARS_EXPERIENCE ||
            '; EDUCATION_LEVEL=' || :OLD.EDUCATION_LEVEL ||
            '; BIOGRAPHY=' || :OLD.BIOGRAPHY ||
            '; EXPECTED_SALARY=' || :OLD.EXPECTED_SALARY ||
            '; DISTRICT=' || :OLD.DISTRICT ||
            '; PROVINCE=' || :OLD.PROVINCE ||
            '; PROFILE_STATUS=' || :OLD.PROFILE_STATUS ||
            '; AVAILABILITY_STATUS=' || :OLD.AVAILABILITY_STATUS;

        v_new_values :=
            'USER_ID=' || :NEW.USER_ID ||
            '; YEARS_EXPERIENCE=' || :NEW.YEARS_EXPERIENCE ||
            '; EDUCATION_LEVEL=' || :NEW.EDUCATION_LEVEL ||
            '; BIOGRAPHY=' || :NEW.BIOGRAPHY ||
            '; EXPECTED_SALARY=' || :NEW.EXPECTED_SALARY ||
            '; DISTRICT=' || :NEW.DISTRICT ||
            '; PROVINCE=' || :NEW.PROVINCE ||
            '; PROFILE_STATUS=' || :NEW.PROFILE_STATUS ||
            '; AVAILABILITY_STATUS=' || :NEW.AVAILABILITY_STATUS;

    ELSIF DELETING THEN
        v_action := 'DELETE';
        v_record_id := :OLD.NANNY_ID;

        v_old_values :=
            'USER_ID=' || :OLD.USER_ID ||
            '; YEARS_EXPERIENCE=' || :OLD.YEARS_EXPERIENCE ||
            '; EDUCATION_LEVEL=' || :OLD.EDUCATION_LEVEL ||
            '; BIOGRAPHY=' || :OLD.BIOGRAPHY ||
            '; EXPECTED_SALARY=' || :OLD.EXPECTED_SALARY ||
            '; DISTRICT=' || :OLD.DISTRICT ||
            '; PROVINCE=' || :OLD.PROVINCE ||
            '; PROFILE_STATUS=' || :OLD.PROFILE_STATUS ||
            '; AVAILABILITY_STATUS=' || :OLD.AVAILABILITY_STATUS;
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME,
        RECORD_ID,
        ACTION_TYPE,
        OLD_VALUES,
        NEW_VALUES,
        ACTOR_USER_ID,
        DB_SESSION_USER
    )
    VALUES (
        'NANNIES',
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 2. PARENTS AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_PARENTS
AFTER INSERT OR UPDATE OR DELETE
ON PARENTS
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

        v_new_values :=
            'USER_ID=' || :NEW.USER_ID ||
            '; ADDRESS=' || :NEW.ADDRESS ||
            '; DISTRICT=' || :NEW.DISTRICT ||
            '; PROVINCE=' || :NEW.PROVINCE ||
            '; OCCUPATION=' || :NEW.OCCUPATION;

    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.PARENT_ID;

        v_old_values :=
            'USER_ID=' || :OLD.USER_ID ||
            '; ADDRESS=' || :OLD.ADDRESS ||
            '; DISTRICT=' || :OLD.DISTRICT ||
            '; PROVINCE=' || :OLD.PROVINCE ||
            '; OCCUPATION=' || :OLD.OCCUPATION;

        v_new_values :=
            'USER_ID=' || :NEW.USER_ID ||
            '; ADDRESS=' || :NEW.ADDRESS ||
            '; DISTRICT=' || :NEW.DISTRICT ||
            '; PROVINCE=' || :NEW.PROVINCE ||
            '; OCCUPATION=' || :NEW.OCCUPATION;

    ELSIF DELETING THEN
        v_action := 'DELETE';
        v_record_id := :OLD.PARENT_ID;

        v_old_values :=
            'USER_ID=' || :OLD.USER_ID ||
            '; ADDRESS=' || :OLD.ADDRESS ||
            '; DISTRICT=' || :OLD.DISTRICT ||
            '; PROVINCE=' || :OLD.PROVINCE ||
            '; OCCUPATION=' || :OLD.OCCUPATION;
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME,
        RECORD_ID,
        ACTION_TYPE,
        OLD_VALUES,
        NEW_VALUES,
        ACTOR_USER_ID,
        DB_SESSION_USER
    )
    VALUES (
        'PARENTS',
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 3. CHILDREN AUDIT TRIGGER
-- Privacy-conscious version:
-- Does not copy children's names, birth dates, gender,
-- or special-care notes into the audit history.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_CHILDREN
AFTER INSERT OR UPDATE OR DELETE
ON CHILDREN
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

        v_new_values :=
            'PARENT_ID=' || :NEW.PARENT_ID;

    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.CHILD_ID;

        v_old_values :=
            'PARENT_ID=' || :OLD.PARENT_ID;

        v_new_values :=
            'PARENT_ID=' || :NEW.PARENT_ID;

    ELSIF DELETING THEN
        v_action := 'DELETE';
        v_record_id := :OLD.CHILD_ID;

        v_old_values :=
            'PARENT_ID=' || :OLD.PARENT_ID;
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME,
        RECORD_ID,
        ACTION_TYPE,
        OLD_VALUES,
        NEW_VALUES,
        ACTOR_USER_ID,
        DB_SESSION_USER
    )
    VALUES (
        'CHILDREN',
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 4. NANNY_SERVICES AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_NANNY_SERVICES
AFTER INSERT OR UPDATE OR DELETE
ON NANNY_SERVICES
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

        v_new_values :=
            'NANNY_ID=' || :NEW.NANNY_ID ||
            '; SERVICE_ID=' || :NEW.SERVICE_ID ||
            '; YEARS_EXPERIENCE=' || :NEW.YEARS_EXPERIENCE ||
            '; SERVICE_DESCRIPTION=' || :NEW.SERVICE_DESCRIPTION;

    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.NANNY_SERVICE_ID;

        v_old_values :=
            'NANNY_ID=' || :OLD.NANNY_ID ||
            '; SERVICE_ID=' || :OLD.SERVICE_ID ||
            '; YEARS_EXPERIENCE=' || :OLD.YEARS_EXPERIENCE ||
            '; SERVICE_DESCRIPTION=' || :OLD.SERVICE_DESCRIPTION;

        v_new_values :=
            'NANNY_ID=' || :NEW.NANNY_ID ||
            '; SERVICE_ID=' || :NEW.SERVICE_ID ||
            '; YEARS_EXPERIENCE=' || :NEW.YEARS_EXPERIENCE ||
            '; SERVICE_DESCRIPTION=' || :NEW.SERVICE_DESCRIPTION;

    ELSIF DELETING THEN
        v_action := 'DELETE';
        v_record_id := :OLD.NANNY_SERVICE_ID;

        v_old_values :=
            'NANNY_ID=' || :OLD.NANNY_ID ||
            '; SERVICE_ID=' || :OLD.SERVICE_ID ||
            '; YEARS_EXPERIENCE=' || :OLD.YEARS_EXPERIENCE ||
            '; SERVICE_DESCRIPTION=' || :OLD.SERVICE_DESCRIPTION;
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME,
        RECORD_ID,
        ACTION_TYPE,
        OLD_VALUES,
        NEW_VALUES,
        ACTOR_USER_ID,
        DB_SESSION_USER
    )
    VALUES (
        'NANNY_SERVICES',
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 5. SERVICES AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_SERVICES
AFTER INSERT OR UPDATE OR DELETE
ON SERVICES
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

        v_new_values :=
            'SERVICE_NAME=' || :NEW.SERVICE_NAME ||
            '; SERVICE_DESCRIPTION=' || :NEW.SERVICE_DESCRIPTION ||
            '; SERVICE_STATUS=' || :NEW.SERVICE_STATUS;

    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.SERVICE_ID;

        v_old_values :=
            'SERVICE_NAME=' || :OLD.SERVICE_NAME ||
            '; SERVICE_DESCRIPTION=' || :OLD.SERVICE_DESCRIPTION ||
            '; SERVICE_STATUS=' || :OLD.SERVICE_STATUS;

        v_new_values :=
            'SERVICE_NAME=' || :NEW.SERVICE_NAME ||
            '; SERVICE_DESCRIPTION=' || :NEW.SERVICE_DESCRIPTION ||
            '; SERVICE_STATUS=' || :NEW.SERVICE_STATUS;

    ELSIF DELETING THEN
        v_action := 'DELETE';
        v_record_id := :OLD.SERVICE_ID;

        v_old_values :=
            'SERVICE_NAME=' || :OLD.SERVICE_NAME ||
            '; SERVICE_DESCRIPTION=' || :OLD.SERVICE_DESCRIPTION ||
            '; SERVICE_STATUS=' || :OLD.SERVICE_STATUS;
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME,
        RECORD_ID,
        ACTION_TYPE,
        OLD_VALUES,
        NEW_VALUES,
        ACTOR_USER_ID,
        DB_SESSION_USER
    )
    VALUES (
        'SERVICES',
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- 6. REVIEWS AUDIT TRIGGER
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AUDIT_REVIEWS
AFTER INSERT OR UPDATE OR DELETE
ON REVIEWS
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

        v_new_values :=
            'CONTRACT_ID=' || :NEW.CONTRACT_ID ||
            '; PARENT_ID=' || :NEW.PARENT_ID ||
            '; NANNY_ID=' || :NEW.NANNY_ID ||
            '; RATING=' || :NEW.RATING ||
            '; REVIEW_COMMENT=' || :NEW.REVIEW_COMMENT;

    ELSIF UPDATING THEN
        v_action := 'UPDATE';
        v_record_id := :NEW.REVIEW_ID;

        v_old_values :=
            'CONTRACT_ID=' || :OLD.CONTRACT_ID ||
            '; PARENT_ID=' || :OLD.PARENT_ID ||
            '; NANNY_ID=' || :OLD.NANNY_ID ||
            '; RATING=' || :OLD.RATING ||
            '; REVIEW_COMMENT=' || :OLD.REVIEW_COMMENT;

        v_new_values :=
            'CONTRACT_ID=' || :NEW.CONTRACT_ID ||
            '; PARENT_ID=' || :NEW.PARENT_ID ||
            '; NANNY_ID=' || :NEW.NANNY_ID ||
            '; RATING=' || :NEW.RATING ||
            '; REVIEW_COMMENT=' || :NEW.REVIEW_COMMENT;

    ELSIF DELETING THEN
        v_action := 'DELETE';
        v_record_id := :OLD.REVIEW_ID;

        v_old_values :=
            'CONTRACT_ID=' || :OLD.CONTRACT_ID ||
            '; PARENT_ID=' || :OLD.PARENT_ID ||
            '; NANNY_ID=' || :OLD.NANNY_ID ||
            '; RATING=' || :OLD.RATING ||
            '; REVIEW_COMMENT=' || :OLD.REVIEW_COMMENT;
    END IF;

    INSERT INTO NANNY_HISTORY_AUDIT (
        TABLE_NAME,
        RECORD_ID,
        ACTION_TYPE,
        OLD_VALUES,
        NEW_VALUES,
        ACTOR_USER_ID,
        DB_SESSION_USER
    )
    VALUES (
        'REVIEWS',
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NANNY_AUDIT_CONTEXT.GET_ACTOR,
        SYS_CONTEXT('USERENV', 'SESSION_USER')
    );
END;
/


-- ============================================================
-- VERIFICATION 1: CHECK ALL SIX TRIGGERS
-- ============================================================

SELECT
    TRIGGER_NAME,
    TABLE_NAME,
    STATUS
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
-- Expected: NO ROWS SELECTED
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

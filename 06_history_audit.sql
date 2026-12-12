-- ============================================================
-- SKILLMATCH RWANDA
-- 06_HISTORY_AUDIT.SQL
-- Records who changed what and when for users, jobs and applications.
--
-- For USER_ID to be populated, the application/session must set
-- CLIENT_IDENTIFIER to the authenticated database user ID.
-- ============================================================

CREATE SEQUENCE SM_AUDIT_SEQ
START WITH 1
INCREMENT BY 1
NOCACHE;

-- Audit user account changes
CREATE OR REPLACE TRIGGER TRG_SM_AUDIT_USERS
AFTER INSERT OR UPDATE OR DELETE ON SM_USERS
FOR EACH ROW
DECLARE
    V_USER_ID NUMBER;
    V_RECORD_ID NUMBER;
    V_ACTION VARCHAR2(50);
    V_OLD_VALUE VARCHAR2(4000);
    V_NEW_VALUE VARCHAR2(4000);
BEGIN
    BEGIN
        V_USER_ID := TO_NUMBER(
            SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER')
        );
    EXCEPTION
        WHEN OTHERS THEN
            V_USER_ID := NULL;
    END;

    IF INSERTING THEN
        V_RECORD_ID := :NEW.USER_ID;
        V_ACTION := 'USER_CREATED';
        V_NEW_VALUE := 'Email=' || :NEW.EMAIL ||
                       '; Status=' || :NEW.ACCOUNT_STATUS ||
                       '; Role=' || :NEW.ROLE_ID;

    ELSIF UPDATING THEN
        V_RECORD_ID := :NEW.USER_ID;
        V_ACTION := 'USER_UPDATED';
        V_OLD_VALUE := 'Email=' || :OLD.EMAIL ||
                       '; Status=' || :OLD.ACCOUNT_STATUS ||
                       '; Role=' || :OLD.ROLE_ID;
        V_NEW_VALUE := 'Email=' || :NEW.EMAIL ||
                       '; Status=' || :NEW.ACCOUNT_STATUS ||
                       '; Role=' || :NEW.ROLE_ID;

    ELSE
        V_RECORD_ID := :OLD.USER_ID;
        V_ACTION := 'USER_DELETED';
        V_OLD_VALUE := 'Email=' || :OLD.EMAIL ||
                       '; Status=' || :OLD.ACCOUNT_STATUS ||
                       '; Role=' || :OLD.ROLE_ID;
    END IF;

    INSERT INTO SM_AUDIT_LOG (
        AUDIT_ID, USER_ID, ACTION_TYPE, TABLE_NAME,
        RECORD_ID, OLD_VALUE, NEW_VALUE,
        ACTION_DETAILS, ACTION_DATE
    )
    VALUES (
        SM_AUDIT_SEQ.NEXTVAL, V_USER_ID, V_ACTION,
        'SM_USERS', V_RECORD_ID, V_OLD_VALUE, V_NEW_VALUE,
        'User account data changed.', SYSTIMESTAMP
    );
END;
/

-- Audit vacancy changes
CREATE OR REPLACE TRIGGER TRG_SM_AUDIT_JOBS
AFTER INSERT OR UPDATE OR DELETE ON SM_JOBS
FOR EACH ROW
DECLARE
    V_USER_ID NUMBER;
    V_RECORD_ID NUMBER;
    V_ACTION VARCHAR2(50);
    V_OLD_VALUE VARCHAR2(4000);
    V_NEW_VALUE VARCHAR2(4000);
BEGIN
    BEGIN
        V_USER_ID := TO_NUMBER(
            SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER')
        );
    EXCEPTION
        WHEN OTHERS THEN
            V_USER_ID := NULL;
    END;

    IF INSERTING THEN
        V_RECORD_ID := :NEW.JOB_ID;
        V_ACTION := 'JOB_CREATED';
        V_NEW_VALUE := 'Title=' || :NEW.JOB_TITLE ||
                       '; Status=' || :NEW.JOB_STATUS;

    ELSIF UPDATING THEN
        V_RECORD_ID := :NEW.JOB_ID;
        V_ACTION := 'JOB_UPDATED';
        V_OLD_VALUE := 'Title=' || :OLD.JOB_TITLE ||
                       '; Status=' || :OLD.JOB_STATUS;
        V_NEW_VALUE := 'Title=' || :NEW.JOB_TITLE ||
                       '; Status=' || :NEW.JOB_STATUS;

    ELSE
        V_RECORD_ID := :OLD.JOB_ID;
        V_ACTION := 'JOB_DELETED';
        V_OLD_VALUE := 'Title=' || :OLD.JOB_TITLE ||
                       '; Status=' || :OLD.JOB_STATUS;
    END IF;

    INSERT INTO SM_AUDIT_LOG (
        AUDIT_ID, USER_ID, ACTION_TYPE, TABLE_NAME,
        RECORD_ID, OLD_VALUE, NEW_VALUE,
        ACTION_DETAILS, ACTION_DATE
    )
    VALUES (
        SM_AUDIT_SEQ.NEXTVAL, V_USER_ID, V_ACTION,
        'SM_JOBS', V_RECORD_ID, V_OLD_VALUE, V_NEW_VALUE,
        'Job vacancy data changed.', SYSTIMESTAMP
    );
END;
/

-- Audit application changes
CREATE OR REPLACE TRIGGER TRG_SM_AUDIT_APPLICATIONS
AFTER INSERT OR UPDATE OR DELETE ON SM_APPLICATIONS
FOR EACH ROW
DECLARE
    V_USER_ID NUMBER;
    V_RECORD_ID NUMBER;
    V_ACTION VARCHAR2(50);
    V_OLD_VALUE VARCHAR2(4000);
    V_NEW_VALUE VARCHAR2(4000);
BEGIN
    BEGIN
        V_USER_ID := TO_NUMBER(
            SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER')
        );
    EXCEPTION
        WHEN OTHERS THEN
            V_USER_ID := NULL;
    END;

    IF INSERTING THEN
        V_RECORD_ID := :NEW.APPLICATION_ID;
        V_ACTION := 'APPLICATION_CREATED';
        V_NEW_VALUE := 'Job=' || :NEW.JOB_ID ||
                       '; Jobseeker=' || :NEW.JOBSEEKER_ID ||
                       '; Status=' || :NEW.APPLICATION_STATUS;

    ELSIF UPDATING THEN
        V_RECORD_ID := :NEW.APPLICATION_ID;
        V_ACTION := 'APPLICATION_UPDATED';
        V_OLD_VALUE := 'Status=' || :OLD.APPLICATION_STATUS;
        V_NEW_VALUE := 'Status=' || :NEW.APPLICATION_STATUS;

    ELSE
        V_RECORD_ID := :OLD.APPLICATION_ID;
        V_ACTION := 'APPLICATION_DELETED';
        V_OLD_VALUE := 'Job=' || :OLD.JOB_ID ||
                       '; Jobseeker=' || :OLD.JOBSEEKER_ID ||
                       '; Status=' || :OLD.APPLICATION_STATUS;
    END IF;

    INSERT INTO SM_AUDIT_LOG (
        AUDIT_ID, USER_ID, ACTION_TYPE, TABLE_NAME,
        RECORD_ID, OLD_VALUE, NEW_VALUE,
        ACTION_DETAILS, ACTION_DATE
    )
    VALUES (
        SM_AUDIT_SEQ.NEXTVAL, V_USER_ID, V_ACTION,
        'SM_APPLICATIONS', V_RECORD_ID, V_OLD_VALUE, V_NEW_VALUE,
        'Job application data changed.', SYSTIMESTAMP
    );
END;
/

SHOW ERRORS TRIGGER TRG_SM_AUDIT_USERS;
SHOW ERRORS TRIGGER TRG_SM_AUDIT_JOBS;
SHOW ERRORS TRIGGER TRG_SM_AUDIT_APPLICATIONS;



SELECT TRIGGER_NAME, STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME IN (
    'TRG_SM_AUDIT_USERS',
    'TRG_SM_AUDIT_JOBS',
    'TRG_SM_AUDIT_APPLICATIONS'
)
ORDER BY TRIGGER_NAME;


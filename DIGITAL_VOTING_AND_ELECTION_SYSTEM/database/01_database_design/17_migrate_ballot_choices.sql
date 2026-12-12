
-- ============================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 17_migrate_ballot_choices.sql
-- PURPOSE: Connect ballot choices to common contest options
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- ============================================================



SET SERVEROUTPUT ON
SET FEEDBACK ON
SET VERIFY OFF

PROMPT
PROMPT ==============================================
PROMPT 1. SAFETY CHECK
PROMPT ==============================================

DECLARE
    V_ROW_COUNT NUMBER;
    V_OLD_COLUMN_COUNT NUMBER;
    V_OLD_FK_COUNT NUMBER;
    V_NEW_OPTION_COUNT NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO V_ROW_COUNT
    FROM BALLOT_CHOICES;

    SELECT COUNT(*)
    INTO V_OLD_COLUMN_COUNT
    FROM USER_TAB_COLUMNS
    WHERE TABLE_NAME = 'BALLOT_CHOICES'
      AND COLUMN_NAME = 'CONTEST_CANDIDATE_ID';

    SELECT COUNT(*)
    INTO V_OLD_FK_COUNT
    FROM USER_CONSTRAINTS
    WHERE TABLE_NAME = 'BALLOT_CHOICES'
      AND CONSTRAINT_NAME = 'FK_CHOICE_CANDIDATE'
      AND CONSTRAINT_TYPE = 'R';

    SELECT COUNT(*)
    INTO V_NEW_OPTION_COUNT
    FROM USER_TAB_COLUMNS
    WHERE TABLE_NAME = 'BALLOT_CHOICES'
      AND COLUMN_NAME = 'OPTION_ID';

    IF V_ROW_COUNT <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20041,
            'Migration stopped: BALLOT_CHOICES contains records.'
        );
    END IF;

    IF V_OLD_COLUMN_COUNT <> 1 OR V_OLD_FK_COUNT <> 1 THEN
        RAISE_APPLICATION_ERROR(
            -20042,
            'Migration stopped: expected old column or foreign key not found.'
        );
    END IF;

    IF V_NEW_OPTION_COUNT <> 0 THEN
        RAISE_APPLICATION_ERROR(
            -20043,
            'Migration stopped: OPTION_ID already exists.'
        );
    END IF;

    DBMS_OUTPUT.PUT_LINE('Safety checks passed.');
    DBMS_OUTPUT.PUT_LINE('BALLOT_CHOICES contains zero records.');
    DBMS_OUTPUT.PUT_LINE('Old candidate column and foreign key found.');
    DBMS_OUTPUT.PUT_LINE('New OPTION_ID column does not yet exist.');
END;
/

PROMPT
PROMPT ==============================================
PROMPT 2. DROP OLD CANDIDATE FOREIGN KEY
PROMPT ==============================================

ALTER TABLE BALLOT_CHOICES
DROP CONSTRAINT FK_CHOICE_CANDIDATE;

PROMPT OLD CANDIDATE FOREIGN KEY DROPPED.

PROMPT
PROMPT ==============================================
PROMPT 3. DROP OLD CANDIDATE COLUMN
PROMPT ==============================================

ALTER TABLE BALLOT_CHOICES
DROP COLUMN CONTEST_CANDIDATE_ID;

PROMPT OLD CANDIDATE COLUMN DROPPED.

PROMPT
PROMPT ==============================================
PROMPT 4. ADD NEW OPTION_ID COLUMN
PROMPT ==============================================

ALTER TABLE BALLOT_CHOICES
ADD (
    OPTION_ID NUMBER NOT NULL
);

PROMPT OPTION_ID COLUMN ADDED.

PROMPT
PROMPT ==============================================
PROMPT 5. ADD OPTION FOREIGN KEY
PROMPT ==============================================

ALTER TABLE BALLOT_CHOICES
ADD CONSTRAINT FK_CHOICE_OPTION
FOREIGN KEY (CONTEST_ID, OPTION_ID)
REFERENCES CONTEST_OPTIONS (CONTEST_ID, OPTION_ID);

PROMPT NEW OPTION FOREIGN KEY CREATED.

PROMPT
PROMPT ==============================================
PROMPT 6. VERIFY BALLOT_CHOICES COLUMNS
PROMPT ==============================================

SELECT
    COLUMN_ID,
    COLUMN_NAME,
    DATA_TYPE,
    NULLABLE
FROM USER_TAB_COLUMNS
WHERE TABLE_NAME = 'BALLOT_CHOICES'
ORDER BY COLUMN_ID;

PROMPT
PROMPT ==============================================
PROMPT 7. VERIFY BALLOT_CHOICES FOREIGN KEYS
PROMPT ==============================================

SELECT
    CONSTRAINT_NAME,
    STATUS,
    R_CONSTRAINT_NAME
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'BALLOT_CHOICES'
  AND CONSTRAINT_TYPE = 'R'
ORDER BY CONSTRAINT_NAME;

PROMPT
PROMPT ==============================================
PROMPT 8. VERIFY ONE CHOICE PER CONTEST
PROMPT ==============================================

SELECT
    CONSTRAINT_NAME,
    CONSTRAINT_TYPE,
    STATUS
FROM USER_CONSTRAINTS
WHERE TABLE_NAME = 'BALLOT_CHOICES'
  AND CONSTRAINT_NAME = 'UQ_BALLOT_CONTEST';

PROMPT
PROMPT ==============================================
PROMPT 9. VERIFY BALLOT_CHOICES ID TRIGGER
PROMPT ==============================================

SELECT
    TRIGGER_NAME,
    STATUS
FROM USER_TRIGGERS
WHERE TRIGGER_NAME = 'TRG_BALLOT_CHOICES_ID';

PROMPT
PROMPT ==============================================
PROMPT 10. VERIFY TABLE ROW COUNT
PROMPT ==============================================

SELECT COUNT(*) AS TOTAL_BALLOT_CHOICES
FROM BALLOT_CHOICES;



-- =========================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 04_test_voting_package.sql
-- PURPOSE: Test successful voting and rejection rules
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- =========================================================


SET SERVEROUTPUT ON
SET DEFINE OFF
SET LINESIZE 180

PROMPT
PROMPT ==========================================
PROMPT TESTING VOTING PACKAGE
PROMPT ==========================================

DECLARE
    V_SELECTIONS VOTING_PKG.T_SELECTIONS;
    V_BALLOT_ID NUMBER;

BEGIN
    -- Load the synthetic presidential selection.
    V_SELECTIONS(1).CONTEST_ID := 1;
    V_SELECTIONS(1).OPTION_ID := 1;

    -- TEST 1: ELIGIBLE VOTER SUCCESSFULLY VOTES.
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('TEST 1: SUCCESSFUL VOTING');

    VOTING_PKG.CAST_VOTE(
        P_VOTER_ID => 1,
        P_ELECTION_ID => 1,
        P_SELECTIONS => V_SELECTIONS,
        P_BALLOT_ID => V_BALLOT_ID
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE(
        'PASS: Eligible voter successfully submitted a ballot.'
    );

    -- TEST 2: SAME VOTER TRIES TO VOTE AGAIN.
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('TEST 2: DUPLICATE VOTE PREVENTION');

    BEGIN
        VOTING_PKG.CAST_VOTE(
            P_VOTER_ID => 1,
            P_ELECTION_ID => 1,
            P_SELECTIONS => V_SELECTIONS,
            P_BALLOT_ID => V_BALLOT_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Duplicate voting was not rejected.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20016 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Duplicate vote correctly rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
                RAISE;
            END IF;
    END;

    -- TEST 3: ACTIVE BUT INELIGIBLE VOTER TRIES TO VOTE.
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('TEST 3: INELIGIBLE VOTER REJECTION');

    BEGIN
        VOTING_PKG.CAST_VOTE(
            P_VOTER_ID => 2,
            P_ELECTION_ID => 1,
            P_SELECTIONS => V_SELECTIONS,
            P_BALLOT_ID => V_BALLOT_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'FAIL: Ineligible voter was not rejected.'
        );

    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = -20015 THEN
                DBMS_OUTPUT.PUT_LINE(
                    'PASS: Ineligible voter correctly rejected.'
                );
                DBMS_OUTPUT.PUT_LINE(SQLERRM);
            ELSE
                DBMS_OUTPUT.PUT_LINE(
                    'UNEXPECTED ERROR: ' || SQLERRM
                );
                RAISE;
            END IF;
    END;

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('VOTING TESTS COMPLETED.');

END;
/

PROMPT
PROMPT ==========================================
PROMPT VERIFYING SAVED VOTING RECORDS
PROMPT ==========================================

SELECT
    BALLOT_ID,
    ELECTION_ID,
    BALLOT_REFERENCE,
    SUBMITTED_AT,
    BALLOT_STATUS
FROM BALLOTS
WHERE ELECTION_ID = 1;

PROMPT
PROMPT BALLOT CHOICES

SELECT
    BC.CHOICE_ID,
    BC.BALLOT_ID,
    BC.CONTEST_ID,
    BC.OPTION_ID,
    CO.DISPLAY_LABEL
FROM BALLOT_CHOICES BC
JOIN CONTEST_OPTIONS CO
    ON CO.OPTION_ID = BC.OPTION_ID
WHERE BC.ELECTION_ID = 1;

PROMPT
PROMPT VOTER PARTICIPATION

SELECT
    PARTICIPATION_ID,
    VOTER_ID,
    ELECTION_ID,
    VOTED_AT
FROM VOTER_PARTICIPATION
WHERE ELECTION_ID = 1;

PROMPT
PROMPT AUDIT LOG

SELECT
    LOG_ID,
    ACTION_TYPE,
    TABLE_NAME,
    DETAILS
FROM AUDIT_LOG
WHERE ACTION_TYPE = 'VOTE_CAST'
ORDER BY LOG_ID;


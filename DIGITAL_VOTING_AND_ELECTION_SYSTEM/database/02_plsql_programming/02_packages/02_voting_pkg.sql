
-- =========================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 02_voting_pkg.sql
-- PURPOSE: Enforce election voting business rules
-- AUTHOR: Umuhoza Chanisse | ID: 27769

-- RULES:
-- 1. Election must be OPEN.
-- 2. Election voting period must be valid.
-- 3. Voter must be ACTIVE.
-- 4. Voter must be ELIGIBLE.
-- 5. Voter cannot vote twice in one election.
-- 6. Contest must belong to the election.
-- 7. Selected option must belong to the contest.
-- 8. All selections are saved as one ballot.
-- =========================================================

SET SERVEROUTPUT ON
SET DEFINE OFF

PROMPT
PROMPT ==========================================
PROMPT CREATING VOTING PACKAGE
PROMPT ==========================================

CREATE OR REPLACE PACKAGE VOTING_PKG AS

    TYPE T_SELECTION_REC IS RECORD (
        CONTEST_ID NUMBER,
        OPTION_ID NUMBER
    );

    TYPE T_SELECTIONS IS TABLE OF T_SELECTION_REC
        INDEX BY PLS_INTEGER;

    FUNCTION IS_ELIGIBLE(
        P_VOTER_ID IN NUMBER,
        P_ELECTION_ID IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE CAST_VOTE(
        P_VOTER_ID IN NUMBER,
        P_ELECTION_ID IN NUMBER,
        P_SELECTIONS IN T_SELECTIONS,
        P_BALLOT_ID OUT NUMBER
    );

END VOTING_PKG;
/

SHOW ERRORS PACKAGE VOTING_PKG

PROMPT
PROMPT ==========================================
PROMPT CREATING VOTING PACKAGE BODY
PROMPT ==========================================

CREATE OR REPLACE PACKAGE BODY VOTING_PKG AS

    -- Check voter eligibility.
    FUNCTION IS_ELIGIBLE(
        P_VOTER_ID IN NUMBER,
        P_ELECTION_ID IN NUMBER
    ) RETURN NUMBER
    IS
        V_COUNT NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO V_COUNT
        FROM VOTERS V
        JOIN VOTER_ELIGIBILITY VE
          ON VE.VOTER_ID = V.VOTER_ID
        WHERE V.VOTER_ID = P_VOTER_ID
          AND VE.ELECTION_ID = P_ELECTION_ID
          AND V.VOTER_STATUS = 'ACTIVE'
          AND VE.ELIGIBILITY_STATUS = 'ELIGIBLE';

        IF V_COUNT > 0 THEN
            RETURN 1;
        ELSE
            RETURN 0;
        END IF;
    END IS_ELIGIBLE;


    -- Validate and record a complete ballot.
    PROCEDURE CAST_VOTE(
        P_VOTER_ID IN NUMBER,
        P_ELECTION_ID IN NUMBER,
        P_SELECTIONS IN T_SELECTIONS,
        P_BALLOT_ID OUT NUMBER
    )
    IS
        V_ELECTION_STATUS ELECTIONS.ELECTION_STATUS%TYPE;
        V_START_DATE ELECTIONS.START_DATE%TYPE;
        V_END_DATE ELECTIONS.END_DATE%TYPE;
        V_VOTER_STATUS VOTERS.VOTER_STATUS%TYPE;
        V_COUNT NUMBER;
        V_INDEX PLS_INTEGER;
        V_BALLOT_REFERENCE VARCHAR2(100);
    BEGIN
        SAVEPOINT BEFORE_CAST_VOTE;

        P_BALLOT_ID := NULL;

        -- RULE 1: At least one selection is required.
        IF P_SELECTIONS.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20010,
                'A ballot must contain at least one selection.'
            );
        END IF;

        -- RULE 2: Election must exist and be OPEN.
        SELECT ELECTION_STATUS, START_DATE, END_DATE
        INTO V_ELECTION_STATUS, V_START_DATE, V_END_DATE
        FROM ELECTIONS
        WHERE ELECTION_ID = P_ELECTION_ID;

        IF V_ELECTION_STATUS <> 'OPEN' THEN
            RAISE_APPLICATION_ERROR(
                -20011,
                'Voting is not open for this election.'
            );
        END IF;

        -- RULE 3: Check the voting period.
        IF V_START_DATE IS NOT NULL
           AND SYSTIMESTAMP < V_START_DATE THEN
            RAISE_APPLICATION_ERROR(
                -20012,
                'The election voting period has not started.'
            );
        END IF;

        IF V_END_DATE IS NOT NULL
           AND SYSTIMESTAMP > V_END_DATE THEN
            RAISE_APPLICATION_ERROR(
                -20013,
                'The election voting period has ended.'
            );
        END IF;

        -- RULE 4: Voter must exist and be ACTIVE.
        SELECT VOTER_STATUS
        INTO V_VOTER_STATUS
        FROM VOTERS
        WHERE VOTER_ID = P_VOTER_ID;

        IF V_VOTER_STATUS <> 'ACTIVE' THEN
            RAISE_APPLICATION_ERROR(
                -20014,
                'Inactive or suspended voters cannot vote.'
            );
        END IF;

        -- RULE 5: Voter must be eligible.
        IF IS_ELIGIBLE(P_VOTER_ID, P_ELECTION_ID) = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20015,
                'Voter is not eligible for this election.'
            );
        END IF;

        -- RULE 6: Prevent duplicate participation.
        SELECT COUNT(*)
        INTO V_COUNT
        FROM VOTER_PARTICIPATION
        WHERE VOTER_ID = P_VOTER_ID
          AND ELECTION_ID = P_ELECTION_ID;

        IF V_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(
                -20016,
                'This voter has already voted in this election.'
            );
        END IF;

        -- RULE 7: Validate every contest and option.
        V_INDEX := P_SELECTIONS.FIRST;

        WHILE V_INDEX IS NOT NULL LOOP

            SELECT COUNT(*)
            INTO V_COUNT
            FROM CONTESTS C
            JOIN CONTEST_OPTIONS O
              ON O.CONTEST_ID = C.CONTEST_ID
            WHERE C.CONTEST_ID =
                      P_SELECTIONS(V_INDEX).CONTEST_ID
              AND C.ELECTION_ID = P_ELECTION_ID
              AND O.OPTION_ID =
                      P_SELECTIONS(V_INDEX).OPTION_ID;

            IF V_COUNT = 0 THEN
                RAISE_APPLICATION_ERROR(
                    -20017,
                    'Invalid contest or option selected.'
                );
            END IF;

            V_INDEX := P_SELECTIONS.NEXT(V_INDEX);

        END LOOP;

        -- RULE 8: Create one ballot for all selections.
        V_BALLOT_REFERENCE :=
            'VOTE-' || RAWTOHEX(SYS_GUID());

        INSERT INTO BALLOTS (
            ELECTION_ID,
            BALLOT_REFERENCE,
            SUBMITTED_AT,
            BALLOT_STATUS
        )
        VALUES (
            P_ELECTION_ID,
            V_BALLOT_REFERENCE,
            SYSTIMESTAMP,
            'SUBMITTED'
        )
        RETURNING BALLOT_ID INTO P_BALLOT_ID;

        -- Save each contest selection.
        V_INDEX := P_SELECTIONS.FIRST;

        WHILE V_INDEX IS NOT NULL LOOP

            INSERT INTO BALLOT_CHOICES (
                BALLOT_ID,
                ELECTION_ID,
                CONTEST_ID,
                OPTION_ID
            )
            VALUES (
                P_BALLOT_ID,
                P_ELECTION_ID,
                P_SELECTIONS(V_INDEX).CONTEST_ID,
                P_SELECTIONS(V_INDEX).OPTION_ID
            );

            V_INDEX := P_SELECTIONS.NEXT(V_INDEX);

        END LOOP;

        -- Record that the voter participated.
        INSERT INTO VOTER_PARTICIPATION (
            VOTER_ID,
            ELECTION_ID,
            VOTED_AT
        )
        VALUES (
            P_VOTER_ID,
            P_ELECTION_ID,
            SYSTIMESTAMP
        );

        -- Record the operation in the audit log.
        SECURITY_PKG.LOG_ACTION(
            NULL,
            'VOTE_CAST',
            'BALLOTS',
            'A ballot was submitted. Ballot ID: ' ||
            P_BALLOT_ID ||
            '. Election ID: ' || P_ELECTION_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'VOTE SUCCESSFULLY RECORDED.'
        );

        DBMS_OUTPUT.PUT_LINE(
            'Ballot ID: ' || P_BALLOT_ID
        );

        DBMS_OUTPUT.PUT_LINE(
            'Selections recorded: ' || P_SELECTIONS.COUNT
        );

        -- No COMMIT here: the caller controls the transaction.

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            ROLLBACK TO BEFORE_CAST_VOTE;
            P_BALLOT_ID := NULL;
            RAISE_APPLICATION_ERROR(
                -20018,
                'Voter or election record was not found.'
            );

        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK TO BEFORE_CAST_VOTE;
            P_BALLOT_ID := NULL;
            RAISE_APPLICATION_ERROR(
                -20019,
                'Duplicate voting or duplicate ballot selection detected.'
            );

        WHEN OTHERS THEN
            ROLLBACK TO BEFORE_CAST_VOTE;
            P_BALLOT_ID := NULL;
            RAISE;

    END CAST_VOTE;

END VOTING_PKG;
/

SHOW ERRORS PACKAGE BODY VOTING_PKG

PROMPT
PROMPT ==========================================
PROMPT VOTING PACKAGE VERIFICATION
PROMPT ==========================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'VOTING_PKG'
ORDER BY OBJECT_TYPE;


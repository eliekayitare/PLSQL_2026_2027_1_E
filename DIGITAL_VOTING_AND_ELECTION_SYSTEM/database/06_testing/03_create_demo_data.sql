
-- =========================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 03_create_demo_data.sql
-- PURPOSE: Create synthetic records for voting tests
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- IMPORTANT:
-- =========================================================



SET SERVEROUTPUT ON
SET DEFINE OFF

PROMPT
PROMPT ==========================================
PROMPT CREATING SYNTHETIC DEMO DATA
PROMPT ==========================================

DECLARE
    V_EXISTING_COUNT NUMBER;

    V_ELECTION_ID NUMBER;
    V_CANDIDATE_ID NUMBER;
    V_CONTEST_ID NUMBER;
    V_OPTION_ID NUMBER;

    V_ELIGIBLE_VOTER_ID NUMBER;
    V_INELIGIBLE_VOTER_ID NUMBER;

BEGIN
    -- SAFETY CHECK: Do not insert duplicate demo records.
    SELECT
        (SELECT COUNT(*) FROM ELECTIONS) +
        (SELECT COUNT(*) FROM VOTERS) +
        (SELECT COUNT(*) FROM VOTER_ELIGIBILITY) +
        (SELECT COUNT(*) FROM CANDIDATES) +
        (SELECT COUNT(*) FROM CONTESTS) +
        (SELECT COUNT(*) FROM CONTEST_OPTIONS) +
        (SELECT COUNT(*) FROM PARTY_LISTS)
    INTO V_EXISTING_COUNT
    FROM DUAL;

    IF V_EXISTING_COUNT > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20050,
            'Safety check failed: demo-related tables are not empty. No records inserted.'
        );
    END IF;

    -- 1. CREATE A DEMONSTRATION ELECTION.
    INSERT INTO ELECTIONS (
        ELECTION_NAME,
        ELECTION_DATE,
        START_DATE,
        END_DATE,
        ELECTION_STATUS,
        DESCRIPTION
    )
    VALUES (
        'DEMO - Digital Voting Test Election 2026',
        DATE '2026-12-11',
        TIMESTAMP '2026-12-10 00:00:00',
        TIMESTAMP '2026-12-12 23:59:59',
        'OPEN',
        'Synthetic election created only to test the voting system.'
    )
    RETURNING ELECTION_ID INTO V_ELECTION_ID;

    -- 2. CREATE A FICTIONAL PRESIDENTIAL CANDIDATE.
    INSERT INTO CANDIDATES (
        FIRST_NAME,
        LAST_NAME,
        DATE_OF_BIRTH,
        BIOGRAPHY
    )
    VALUES (
        'Demo',
        'Candidate',
        DATE '1975-01-01',
        'Fictional candidate created for software testing only.'
    )
    RETURNING CANDIDATE_ID INTO V_CANDIDATE_ID;

    -- 3. CREATE A PRESIDENTIAL CONTEST.
    -- AREA_ID 1 = Rwanda (National).
    INSERT INTO CONTESTS (
        ELECTION_ID,
        AREA_ID,
        CONTEST_TYPE,
        SEATS_AVAILABLE,
        DESCRIPTION
    )
    VALUES (
        V_ELECTION_ID,
        1,
        'PRESIDENTIAL',
        1,
        'Synthetic national presidential contest for testing.'
    )
    RETURNING CONTEST_ID INTO V_CONTEST_ID;

    -- 4. CREATE THE CANDIDATE'S BALLOT OPTION.
    INSERT INTO CONTEST_OPTIONS (
        CONTEST_ID,
        CANDIDATE_ID,
        PARTY_LIST_ID,
        OPTION_NUMBER,
        DISPLAY_LABEL
    )
    VALUES (
        V_CONTEST_ID,
        V_CANDIDATE_ID,
        NULL,
        1,
        'Demo Candidate'
    )
    RETURNING OPTION_ID INTO V_OPTION_ID;

    -- 5. CREATE AN ACTIVE, ELIGIBLE SYNTHETIC VOTER.
    -- DISTRICT_ID 1 = Gasabo.
    INSERT INTO VOTERS (
        NATIONAL_ID,
        FIRST_NAME,
        LAST_NAME,
        DATE_OF_BIRTH,
        GENDER,
        DISTRICT_ID,
        REGISTRATION_DATE,
        VOTER_STATUS
    )
    VALUES (
        'DEMO-27769-001',
        'Demo',
        'EligibleVoter',
        DATE '1998-05-12',
        'FEMALE',
        1,
        TRUNC(SYSDATE),
        'ACTIVE'
    )
    RETURNING VOTER_ID INTO V_ELIGIBLE_VOTER_ID;

    INSERT INTO VOTER_ELIGIBILITY (
        VOTER_ID,
        ELECTION_ID,
        ELIGIBILITY_STATUS,
        REASON
    )
    VALUES (
        V_ELIGIBLE_VOTER_ID,
        V_ELECTION_ID,
        'ELIGIBLE',
        'Synthetic eligible voter created for testing.'
    );

    -- 6. CREATE A SECOND ACTIVE BUT INELIGIBLE SYNTHETIC VOTER.
    INSERT INTO VOTERS (
        NATIONAL_ID,
        FIRST_NAME,
        LAST_NAME,
        DATE_OF_BIRTH,
        GENDER,
        DISTRICT_ID,
        REGISTRATION_DATE,
        VOTER_STATUS
    )
    VALUES (
        'DEMO-27769-002',
        'Demo',
        'IneligibleVoter',
        DATE '1997-06-15',
        'MALE',
        1,
        TRUNC(SYSDATE),
        'ACTIVE'
    )
    RETURNING VOTER_ID INTO V_INELIGIBLE_VOTER_ID;

    INSERT INTO VOTER_ELIGIBILITY (
        VOTER_ID,
        ELECTION_ID,
        ELIGIBILITY_STATUS,
        REASON
    )
    VALUES (
        V_INELIGIBLE_VOTER_ID,
        V_ELECTION_ID,
        'INELIGIBLE',
        'Synthetic ineligible voter created to test rejection.'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('DEMO DATA CREATED SUCCESSFULLY.');
    DBMS_OUTPUT.PUT_LINE('----------------------------------');
    DBMS_OUTPUT.PUT_LINE('Election ID: ' || V_ELECTION_ID);
    DBMS_OUTPUT.PUT_LINE('Candidate ID: ' || V_CANDIDATE_ID);
    DBMS_OUTPUT.PUT_LINE('Contest ID: ' || V_CONTEST_ID);
    DBMS_OUTPUT.PUT_LINE('Option ID: ' || V_OPTION_ID);
    DBMS_OUTPUT.PUT_LINE('Eligible voter ID: ' || V_ELIGIBLE_VOTER_ID);
    DBMS_OUTPUT.PUT_LINE('Ineligible voter ID: ' || V_INELIGIBLE_VOTER_ID);
    DBMS_OUTPUT.PUT_LINE('Election status: OPEN');
    DBMS_OUTPUT.PUT_LINE('Synthetic records only.');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('DEMO DATA CREATION FAILED.');
        DBMS_OUTPUT.PUT_LINE(SQLERRM);
        RAISE;
END;
/

PROMPT
PROMPT ==========================================
PROMPT VERIFYING DEMO RECORDS
PROMPT ==========================================

SELECT
    E.ELECTION_ID,
    E.ELECTION_NAME,
    E.ELECTION_STATUS,
    C.CONTEST_ID,
    C.CONTEST_TYPE,
    O.OPTION_ID,
    O.DISPLAY_LABEL
FROM ELECTIONS E
JOIN CONTESTS C
    ON C.ELECTION_ID = E.ELECTION_ID
JOIN CONTEST_OPTIONS O
    ON O.CONTEST_ID = C.CONTEST_ID
WHERE E.ELECTION_NAME =
    'DEMO - Digital Voting Test Election 2026';

PROMPT
PROMPT VOTER ELIGIBILITY

SELECT
    V.VOTER_ID,
    V.FIRST_NAME,
    V.LAST_NAME,
    V.VOTER_STATUS,
    VE.ELIGIBILITY_STATUS,
    VE.REASON
FROM VOTERS V
JOIN VOTER_ELIGIBILITY VE
    ON VE.VOTER_ID = V.VOTER_ID
ORDER BY V.VOTER_ID;


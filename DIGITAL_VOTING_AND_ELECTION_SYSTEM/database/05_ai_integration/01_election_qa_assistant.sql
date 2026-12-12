
-- ============================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 01_election_qa_assistant.sql
-- PURPOSE: Database-powered election question and answer assistant
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- DATA: Rwanda 2024 Election Results
-- ============================================================

CREATE OR REPLACE PACKAGE ELECTION_QA_PKG AS

    FUNCTION ANSWER_QUESTION(
        P_QUESTION IN VARCHAR2
    ) RETURN VARCHAR2;

END ELECTION_QA_PKG;
/

CREATE OR REPLACE PACKAGE BODY ELECTION_QA_PKG AS

    FUNCTION ANSWER_QUESTION(
        P_QUESTION IN VARCHAR2
    ) RETURN VARCHAR2
    IS
        V_QUESTION VARCHAR2(1000);
        V_ANSWER VARCHAR2(4000);
        V_NAME VARCHAR2(150);
        V_VOTES NUMBER;
        V_SHARE NUMBER;
        V_SEATS NUMBER;
        V_REGISTERED NUMBER;
        V_CAST NUMBER;
        V_VALID NUMBER;
        V_INVALID NUMBER;

    BEGIN

        V_QUESTION := UPPER(TRIM(P_QUESTION));

        IF V_QUESTION IS NULL THEN
            RETURN 'Please enter a question.';
        END IF;

        -- QUESTION 1: PRESIDENTIAL WINNER
        IF V_QUESTION LIKE '%PRESIDENT%'
           OR V_QUESTION LIKE '%KAGAME%'
           OR V_QUESTION LIKE '%PRESIDENTIAL WINNER%'
        THEN

            SELECT RESULT_NAME, TOTAL_VOTES, VOTE_SHARE
            INTO V_NAME, V_VOTES, V_SHARE
            FROM (
                SELECT
                    RESULT_NAME,
                    SUM(VOTES) AS TOTAL_VOTES,
                    MAX(VOTE_SHARE_PERCENT) AS VOTE_SHARE
                FROM RW24_CLEAN_RESULTS
                WHERE UPPER(ELECTION_TYPE) LIKE 'PRESIDENTIAL%'
                  AND LOAD_ID = 2
                GROUP BY RESULT_NAME
                ORDER BY SUM(VOTES) DESC
            )
            WHERE ROWNUM = 1;

            V_ANSWER := 'The leading candidate in the 2024 Rwanda presidential results was '
                || V_NAME || ', with '
                || TO_CHAR(V_VOTES, 'FM999,999,999,990')
                || ' votes, representing '
                || TO_CHAR(V_SHARE, 'FM990D00')
                || '%.';

            RETURN V_ANSWER;

        -- QUESTION 2: PARLIAMENTARY WINNER
        ELSIF V_QUESTION LIKE '%PARLIAMENT%'
           OR V_QUESTION LIKE '%PARTY%'
        THEN

            SELECT RESULT_NAME, VOTES, VOTE_SHARE_PERCENT,
                   NVL(DIRECTLY_ELECTED_SEATS, 0)
            INTO V_NAME, V_VOTES, V_SHARE, V_SEATS
            FROM (
                SELECT RESULT_NAME, VOTES, VOTE_SHARE_PERCENT,
                       DIRECTLY_ELECTED_SEATS
                FROM RW24_CLEAN_RESULTS
                WHERE UPPER(ELECTION_TYPE) LIKE 'PARLIAMENTARY%'
                  AND LOAD_ID = 2
                ORDER BY VOTES DESC
            )
            WHERE ROWNUM = 1;

            V_ANSWER := 'The leading parliamentary party or candidate was '
                || V_NAME || ', with '
                || TO_CHAR(V_VOTES, 'FM999,999,999,990')
                || ' votes, '
                || TO_CHAR(V_SHARE, 'FM990D00')
                || '% of recorded votes, and '
                || TO_CHAR(V_SEATS)
                || ' directly elected seats represented in this dataset.';

            RETURN V_ANSWER;

        -- QUESTION 3: TURNOUT
        ELSIF V_QUESTION LIKE '%TURNOUT%'
           OR V_QUESTION LIKE '%PARTICIPATION%'
        THEN

            SELECT REGISTERED_VOTERS, TOTAL_VOTES_CAST
            INTO V_REGISTERED, V_CAST
            FROM RW24_CLEAN_TURNOUT
            WHERE ELECTION_CODE = 'RW-2024-PRES'
              AND LOAD_ID = 2;

            V_ANSWER := 'Rwanda 2024 presidential election turnout: '
                || TO_CHAR(
                    ROUND((V_CAST / V_REGISTERED) * 100, 2),
                    'FM990D00'
                )
                || '%. Registered voters: '
                || TO_CHAR(V_REGISTERED, 'FM999,999,999,990')
                || '. Votes cast: '
                || TO_CHAR(V_CAST, 'FM999,999,999,990')
                || '.';

            RETURN V_ANSWER;

        -- QUESTION 4: INVALID VOTES
        ELSIF V_QUESTION LIKE '%INVALID%'
           OR V_QUESTION LIKE '%REJECTED VOTE%'
        THEN

            SELECT INVALID_VOTES_NEC
            INTO V_INVALID
            FROM RW24_CLEAN_TURNOUT
            WHERE ELECTION_CODE = 'RW-2024-PRES'
              AND LOAD_ID = 2;

            V_ANSWER := 'The NEC recorded '
                || TO_CHAR(V_INVALID, 'FM999,999,999,990')
                || ' invalid votes in the 2024 presidential election. '
                || 'The parliamentary election recorded 6,423 invalid votes. '
                || 'International IDEA reports different invalid-vote rates, '
                || 'which this project keeps separate for transparency.';

            RETURN V_ANSWER;

        -- QUESTION 5: TOTAL PRESIDENTIAL VOTES
        ELSIF V_QUESTION LIKE '%TOTAL VOTE%'
           OR V_QUESTION LIKE '%PRESIDENTIAL VOTE%'
        THEN

            SELECT SUM(VOTES)
            INTO V_VOTES
            FROM RW24_CLEAN_RESULTS
            WHERE UPPER(ELECTION_TYPE) LIKE 'PRESIDENTIAL%'
              AND LOAD_ID = 2;

            V_ANSWER := 'The total presidential valid votes represented '
                || TO_CHAR(V_VOTES, 'FM999,999,999,990')
                || ' across the six reporting areas in the dataset.';

            RETURN V_ANSWER;

        -- QUESTION 6: GENERAL PROJECT INFORMATION
        ELSIF V_QUESTION LIKE '%FINDING%'
           OR V_QUESTION LIKE '%SUMMARY%'
        THEN

            V_ANSWER := 'Main findings from Rwanda 2024: '
                || 'Paul Kagame received 8,822,794 presidential votes '
                || '(99.18%); FPR-Inkotanyi received 6,126,433 parliamentary '
                || 'votes (68.83%) and 37 of the 53 directly elected seats '
                || 'represented in the dataset; calculated voter turnout '
                || 'was approximately 98.2%.';

            RETURN V_ANSWER;

        ELSE

            RETURN 'Sorry, I could not understand that question. '
                || 'Try asking about the presidential election, '
                || 'parliamentary results, turnout, invalid votes, '
                || 'or the main findings.';

        END IF;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 'No matching election data was found in the clean database.';

        WHEN TOO_MANY_ROWS THEN
            RETURN 'The database returned more than one matching record.';

        WHEN OTHERS THEN
            RETURN 'An error occurred while answering the question: '
                || SQLERRM;

    END ANSWER_QUESTION;

END ELECTION_QA_PKG;
/

-- ============================================================
-- TESTING THE ELECTION QUESTION AND ANSWER ASSISTANT
-- ============================================================

SET SERVEROUTPUT ON;

BEGIN

    DBMS_OUTPUT.PUT_LINE('======================================');
    DBMS_OUTPUT.PUT_LINE('RWANDA ELECTION Q&A ASSISTANT');
    DBMS_OUTPUT.PUT_LINE('======================================');

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('QUESTION 1: Who won the presidential election?');
    DBMS_OUTPUT.PUT_LINE(
        ELECTION_QA_PKG.ANSWER_QUESTION(
            'Who won the presidential election?'
        )
    );

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('QUESTION 2: Which party received the most votes?');
    DBMS_OUTPUT.PUT_LINE(
        ELECTION_QA_PKG.ANSWER_QUESTION(
            'Which party received the most parliamentary votes?'
        )
    );

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('QUESTION 3: What was the voter turnout?');
    DBMS_OUTPUT.PUT_LINE(
        ELECTION_QA_PKG.ANSWER_QUESTION(
            'What was the voter turnout?'
        )
    );

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('QUESTION 4: How many invalid votes were recorded?');
    DBMS_OUTPUT.PUT_LINE(
        ELECTION_QA_PKG.ANSWER_QUESTION(
            'How many invalid votes were recorded?'
        )
    );

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('QUESTION 5: What are the main findings?');
    DBMS_OUTPUT.PUT_LINE(
        ELECTION_QA_PKG.ANSWER_QUESTION(
            'Give me the main findings.'
        )
    );

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('Q&A ASSISTANT TESTING COMPLETED.');

END;
/

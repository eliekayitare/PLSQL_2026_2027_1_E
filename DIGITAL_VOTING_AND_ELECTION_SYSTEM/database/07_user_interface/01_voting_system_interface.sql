
-- ============================================================
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 01_voting_system_interface.sql
-- PURPOSE: Simple PL/SQL election system user interface
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- ============================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

CREATE OR REPLACE PROCEDURE SHOW_ELECTION_MENU
IS
    V_CHOICE NUMBER;
    V_QUESTION VARCHAR2(1000);
    V_ANSWER VARCHAR2(4000);

BEGIN

    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('       RWANDA DIGITAL VOTING SYSTEM');
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('1. View Presidential Election Results');
    DBMS_OUTPUT.PUT_LINE('2. View Parliamentary Election Results');
    DBMS_OUTPUT.PUT_LINE('3. View Voter Turnout');
    DBMS_OUTPUT.PUT_LINE('4. View Invalid Votes');
    DBMS_OUTPUT.PUT_LINE('5. View Main Election Findings');
    DBMS_OUTPUT.PUT_LINE('6. Ask the Election Q&A Assistant');
    DBMS_OUTPUT.PUT_LINE('0. Exit');
    DBMS_OUTPUT.PUT_LINE('============================================');

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('This procedure displays the system menu.');
    DBMS_OUTPUT.PUT_LINE('Use RUN_ELECTION_MENU with your selected option.');

END;
/

CREATE OR REPLACE PROCEDURE RUN_ELECTION_MENU(
    P_CHOICE IN NUMBER,
    P_QUESTION IN VARCHAR2 DEFAULT NULL
)
IS
    V_NAME VARCHAR2(150);
    V_VOTES NUMBER;
    V_SHARE NUMBER;
    V_REGISTERED NUMBER;
    V_CAST NUMBER;
    V_INVALID NUMBER;
    V_ANSWER VARCHAR2(4000);

BEGIN

    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('             SYSTEM RESPONSE');
    DBMS_OUTPUT.PUT_LINE('============================================');

    CASE P_CHOICE

        WHEN 1 THEN

            DBMS_OUTPUT.PUT_LINE('PRESIDENTIAL ELECTION RESULTS');

            FOR R IN (
                SELECT RESULT_NAME,
                       SUM(VOTES) TOTAL_VOTES,
                       MAX(VOTE_SHARE_PERCENT) VOTE_SHARE
                FROM RW24_CLEAN_RESULTS
                WHERE UPPER(ELECTION_TYPE) LIKE 'PRESIDENTIAL%'
                  AND LOAD_ID = 2
                GROUP BY RESULT_NAME
                ORDER BY SUM(VOTES) DESC
            )
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    R.RESULT_NAME || ': ' ||
                    TO_CHAR(R.TOTAL_VOTES, 'FM999,999,999,990') ||
                    ' votes (' ||
                    TO_CHAR(R.VOTE_SHARE, 'FM990D00') || '%)'
                );
            END LOOP;

        WHEN 2 THEN

            DBMS_OUTPUT.PUT_LINE('PARLIAMENTARY ELECTION RESULTS');

            FOR R IN (
                SELECT RESULT_NAME,
                       VOTES,
                       VOTE_SHARE_PERCENT,
                       DIRECTLY_ELECTED_SEATS
                FROM RW24_CLEAN_RESULTS
                WHERE UPPER(ELECTION_TYPE) LIKE 'PARLIAMENTARY%'
                  AND LOAD_ID = 2
                ORDER BY VOTES DESC
            )
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    R.RESULT_NAME || ': ' ||
                    TO_CHAR(R.VOTES, 'FM999,999,999,990') ||
                    ' votes (' ||
                    TO_CHAR(R.VOTE_SHARE_PERCENT, 'FM990D00') ||
                    '%), Seats: ' ||
                    NVL(TO_CHAR(R.DIRECTLY_ELECTED_SEATS), '0')
                );
            END LOOP;

        WHEN 3 THEN

            DBMS_OUTPUT.PUT_LINE('VOTER TURNOUT');

            SELECT REGISTERED_VOTERS, TOTAL_VOTES_CAST
            INTO V_REGISTERED, V_CAST
            FROM RW24_CLEAN_TURNOUT
            WHERE ELECTION_CODE = 'RW-2024-PRES'
              AND LOAD_ID = 2;

            DBMS_OUTPUT.PUT_LINE(
                'Registered voters: ' ||
                TO_CHAR(V_REGISTERED, 'FM999,999,999,990')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Votes cast: ' ||
                TO_CHAR(V_CAST, 'FM999,999,999,990')
            );

            DBMS_OUTPUT.PUT_LINE(
                'Turnout: ' ||
                TO_CHAR(
                    ROUND(V_CAST / V_REGISTERED * 100, 2),
                    'FM990D00'
                ) || '%'
            );

        WHEN 4 THEN

            DBMS_OUTPUT.PUT_LINE('INVALID VOTES');

            FOR R IN (
                SELECT ELECTION_TYPE, INVALID_VOTES_NEC
                FROM RW24_CLEAN_TURNOUT
                WHERE LOAD_ID = 2
                ORDER BY ELECTION_TYPE
            )
            LOOP
                DBMS_OUTPUT.PUT_LINE(
                    R.ELECTION_TYPE || ': ' ||
                    TO_CHAR(
                        R.INVALID_VOTES_NEC,
                        'FM999,999,999,990'
                    ) || ' invalid votes (NEC)'
                );
            END LOOP;

        WHEN 5 THEN

            DBMS_OUTPUT.PUT_LINE('MAIN ELECTION FINDINGS');

            DBMS_OUTPUT.PUT_LINE(
                '1. Paul Kagame received 8,822,794 votes (99.18%).'
            );

            DBMS_OUTPUT.PUT_LINE(
                '2. FPR-Inkotanyi received 6,126,433 votes (68.83%) '
                || 'and 37 of the 53 directly elected seats represented '
                || 'in the dataset.'
            );

            DBMS_OUTPUT.PUT_LINE(
                '3. Calculated voter turnout was approximately 98.2%.'
            );

        WHEN 6 THEN

            IF P_QUESTION IS NULL THEN
                DBMS_OUTPUT.PUT_LINE(
                    'Please provide a question to the Q&A assistant.'
                );
            ELSE
                V_ANSWER :=
                    ELECTION_QA_PKG.ANSWER_QUESTION(P_QUESTION);

                DBMS_OUTPUT.PUT_LINE('YOUR QUESTION: ' || P_QUESTION);
                DBMS_OUTPUT.PUT_LINE('ANSWER: ' || V_ANSWER);
            END IF;

        WHEN 0 THEN

            DBMS_OUTPUT.PUT_LINE('Thank you for using the system.');

        ELSE

            DBMS_OUTPUT.PUT_LINE(
                'Invalid menu choice. Please select 0 to 6.'
            );

    END CASE;

    DBMS_OUTPUT.PUT_LINE('============================================');

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(
            'No matching data found in the election database.'
        );

    WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(
            'System error: ' || SQLERRM
        );

END;
/

-- ============================================================
-- TESTING THE USER INTERFACE
-- ============================================================

BEGIN
    SHOW_ELECTION_MENU;
END;
/

BEGIN
    RUN_ELECTION_MENU(1);
    RUN_ELECTION_MENU(2);
    RUN_ELECTION_MENU(3);
    RUN_ELECTION_MENU(4);
    RUN_ELECTION_MENU(5);
    RUN_ELECTION_MENU(6, 'Who won the presidential election?');
    RUN_ELECTION_MENU(0);
END;
/


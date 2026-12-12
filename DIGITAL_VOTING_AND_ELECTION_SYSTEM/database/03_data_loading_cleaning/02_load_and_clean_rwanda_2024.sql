
CREATE OR REPLACE PROCEDURE PR_LOAD_RW24_CLEAN_DATA
AS
    v_bad NUMBER;
    v_count NUMBER;
    v_results_loaded NUMBER := 0;
    v_turnout_loaded NUMBER := 0;
    v_load_id NUMBER := 2;

BEGIN
    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('RWANDA 2024 DATA CLEANING AND LOADING');
    DBMS_OUTPUT.PUT_LINE('==========================================');

    -- 1. Prevent accidental duplicate loading
    SELECT COUNT(*)
    INTO v_count
    FROM RW24_CLEAN_RESULTS
    WHERE LOAD_ID = v_load_id;

    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20051,
            'This load has already inserted election results.'
        );
    END IF;

    SELECT COUNT(*)
    INTO v_count
    FROM RW24_CLEAN_TURNOUT
    WHERE LOAD_ID = v_load_id;

    IF v_count > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20052,
            'This load has already inserted turnout records.'
        );
    END IF;

    -- 2. Check expected staging record counts
    SELECT COUNT(*) INTO v_count
    FROM STG_PRESIDENTIAL_AREA;

    IF v_count <> 18 THEN
        RAISE_APPLICATION_ERROR(-20053,
            'Expected 18 presidential records.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM STG_PARLIAMENTARY;

    IF v_count <> 7 THEN
        RAISE_APPLICATION_ERROR(-20054,
            'Expected 7 parliamentary records.');
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM STG_TURNOUT;

    IF v_count <> 2 THEN
        RAISE_APPLICATION_ERROR(-20055,
            'Expected 2 turnout records.');
    END IF;

    -- 3. Validate presidential records
    SELECT COUNT(*)
    INTO v_bad
    FROM STG_PRESIDENTIAL_AREA
    WHERE ELECTION_CODE IS NULL
       OR CANDIDATE_NAME IS NULL
       OR REPORTING_AREA IS NULL
       OR VOTES IS NULL
       OR VOTES < 0
       OR RESULT_STATUS <> 'Final';

    IF v_bad > 0 THEN
        RAISE_APPLICATION_ERROR(-20056,
            'Invalid presidential records detected.');
    END IF;

    -- Check presidential duplicate records
    SELECT COUNT(*)
    INTO v_bad
    FROM (
        SELECT ELECTION_CODE, CANDIDATE_NAME, REPORTING_AREA
        FROM STG_PRESIDENTIAL_AREA
        GROUP BY ELECTION_CODE, CANDIDATE_NAME, REPORTING_AREA
        HAVING COUNT(*) > 1
    );

    IF v_bad > 0 THEN
        RAISE_APPLICATION_ERROR(-20057,
            'Duplicate presidential records detected.');
    END IF;

    -- Check presidential area totals against national totals
    SELECT COUNT(*)
    INTO v_bad
    FROM (
        SELECT CANDIDATE_NAME
        FROM STG_PRESIDENTIAL_AREA
        GROUP BY CANDIDATE_NAME
        HAVING SUM(VOTES) <> MAX(NATIONAL_VOTES_CROSS_CHECKED)
    );

    IF v_bad > 0 THEN
        RAISE_APPLICATION_ERROR(-20058,
            'Presidential area totals do not match national totals.');
    END IF;

    -- 4. Validate parliamentary records
    SELECT COUNT(*)
    INTO v_bad
    FROM STG_PARLIAMENTARY
    WHERE ELECTION_CODE IS NULL
       OR PARTY_OR_CANDIDATE IS NULL
       OR VOTES IS NULL
       OR VOTES < 0
       OR RESULT_STATUS <> 'Final';

    IF v_bad > 0 THEN
        RAISE_APPLICATION_ERROR(-20059,
            'Invalid parliamentary records detected.');
    END IF;

    -- Check parliamentary vote totals
    SELECT COUNT(*)
    INTO v_bad
    FROM (
        SELECT P.ELECTION_CODE
        FROM STG_PARLIAMENTARY P
        JOIN STG_TURNOUT T
          ON T.ELECTION_CODE = P.ELECTION_CODE
        GROUP BY P.ELECTION_CODE, T.NEC_VALID_VOTES
        HAVING SUM(P.VOTES) <> T.NEC_VALID_VOTES
    );

    IF v_bad > 0 THEN
        RAISE_APPLICATION_ERROR(-20062,
            'Parliamentary vote totals do not match NEC valid votes.');
    END IF;

    -- Check parliamentary directly elected seats
    SELECT NVL(SUM(DIRECTLY_ELECTED_SEATS), 0)
    INTO v_count
    FROM STG_PARLIAMENTARY;

    IF v_count <> 53 THEN
        RAISE_APPLICATION_ERROR(-20060,
            'Parliamentary directly elected seat total is not 53.');
    END IF;

    -- 5. Validate turnout calculations
    SELECT COUNT(*)
    INTO v_bad
    FROM STG_TURNOUT
    WHERE REGISTERED_VOTERS IS NULL
       OR TOTAL_VOTES_CAST IS NULL
       OR NEC_VALID_VOTES IS NULL
       OR NEC_INVALID_VOTES IS NULL
       OR REGISTERED_VOTERS < TOTAL_VOTES_CAST
       OR TOTAL_VOTES_CAST <> NEC_VALID_VOTES + NEC_INVALID_VOTES;

    IF v_bad > 0 THEN
        RAISE_APPLICATION_ERROR(-20061,
            'Turnout data validation failed.');
    END IF;

    -- 6. Load presidential results
    INSERT INTO RW24_CLEAN_RESULTS (
        CLEAN_RESULT_ID,
        ELECTION_CODE,
        ELECTION_TYPE,
        RESULT_NAME,
        REPORTING_AREA,
        VOTES,
        VOTE_SHARE_PERCENT,
        NATIONAL_VOTES_CROSS_CHECKED,
        RESULT_STATUS,
        SOURCE_ID,
        LOAD_ID
    )
    SELECT
        SEQ_RW24_CLEAN_RESULTS.NEXTVAL,
        ELECTION_CODE,
        ELECTION_TYPE,
        CANDIDATE_NAME,
        REPORTING_AREA,
        VOTES,
        NATIONAL_VOTE_SHARE_PERCENT,
        NATIONAL_VOTES_CROSS_CHECKED,
        RESULT_STATUS,
        'SRC-NEC-FINAL-2024',
        v_load_id
    FROM STG_PRESIDENTIAL_AREA;

    v_results_loaded := SQL%ROWCOUNT;

    -- 7. Load parliamentary results
    INSERT INTO RW24_CLEAN_RESULTS (
        CLEAN_RESULT_ID,
        ELECTION_CODE,
        ELECTION_TYPE,
        RESULT_NAME,
        REPORTING_AREA,
        VOTES,
        VOTE_SHARE_PERCENT,
        DIRECTLY_ELECTED_SEATS,
        SEAT_SCOPE,
        RESULT_STATUS,
        SOURCE_ID,
        LOAD_ID
    )
    SELECT
        SEQ_RW24_CLEAN_RESULTS.NEXTVAL,
        ELECTION_CODE,
        ELECTION_TYPE,
        PARTY_OR_CANDIDATE,
        'National',
        VOTES,
        VOTE_SHARE_PERCENT,
        DIRECTLY_ELECTED_SEATS,
        SEAT_SCOPE,
        RESULT_STATUS,
        'SRC-NEC-FINAL-2024',
        v_load_id
    FROM STG_PARLIAMENTARY;

    v_results_loaded := v_results_loaded + SQL%ROWCOUNT;

    -- 8. Load turnout records
    INSERT INTO RW24_CLEAN_TURNOUT (
        CLEAN_TURNOUT_ID,
        ELECTION_CODE,
        ELECTION_TYPE,
        REFERENCE_DATE,
        REGISTERED_VOTERS,
        TOTAL_VOTES_CAST,
        VALID_VOTES_NEC,
        INVALID_VOTES_NEC,
        TURNOUT_PERCENT_IDEA,
        INVALID_RATE_PERCENT_IDEA,
        SOURCE_TURNOUT,
        SOURCE_VALID_INVALID,
        DATA_QUALITY_NOTE,
        LOAD_ID
    )
    SELECT
        SEQ_RW24_CLEAN_TURNOUT.NEXTVAL,
        ELECTION_CODE,
        ELECTION_TYPE,
        IDEA_REFERENCE_DATE,
        REGISTERED_VOTERS,
        TOTAL_VOTES_CAST,
        NEC_VALID_VOTES,
        NEC_INVALID_VOTES,
        IDEA_TURNOUT_PERCENT,
        IDEA_INVALID_RATE,
        SOURCE_TURNOUT,
        SOURCE_VALID_INVALID,
        DATA_QUALITY_NOTE,
        v_load_id
    FROM STG_TURNOUT;

    v_turnout_loaded := SQL%ROWCOUNT;

    -- 9. Record IDEA and NEC invalid-rate differences
    INSERT INTO RW24_DATA_QUALITY_LOG (
        QUALITY_LOG_ID,
        LOAD_ID,
        TABLE_NAME,
        RECORD_KEY,
        ISSUE_TYPE,
        ISSUE_DETAILS,
        SEVERITY,
        RESOLUTION_STATUS
    )
    SELECT
        SEQ_RW24_QUALITY_LOG.NEXTVAL,
        v_load_id,
        'STG_TURNOUT',
        ELECTION_CODE,
        'SOURCE_RATE_DIFFERENCE',
        'IDEA invalid-vote rate differs from the rate calculated using NEC invalid and total votes. Both source values are preserved.',
        'WARNING',
        'REVIEW'
    FROM STG_TURNOUT
    WHERE ABS(
        IDEA_INVALID_RATE -
        (NEC_INVALID_VOTES / TOTAL_VOTES_CAST * 100)
    ) > 0.01;

    -- 10. Record completed data load
    INSERT INTO DATA_LOAD_LOG (
        LOAD_ID,
        SOURCE_NAME,
        LOAD_DATE,
        ROWS_LOADED,
        ROWS_REJECTED,
        LOAD_STATUS,
        DESCRIPTION
    )
    VALUES (
        v_load_id,
        'Rwanda 2024 Election Workbook',
        SYSTIMESTAMP,
        v_results_loaded + v_turnout_loaded,
        0,
        'COMPLETED',
        'Validated presidential, parliamentary and turnout data loaded from six Excel staging tables.'
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('DATA CLEANING AND LOADING COMPLETED.');
    DBMS_OUTPUT.PUT_LINE('Result records loaded: ' || v_results_loaded);
    DBMS_OUTPUT.PUT_LINE('Turnout records loaded: ' || v_turnout_loaded);
    DBMS_OUTPUT.PUT_LINE(
        'Total records loaded: ' ||
        (v_results_loaded + v_turnout_loaded)
    );

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('DATA LOADING FAILED: ' || SQLERRM);
        RAISE;
END;
/

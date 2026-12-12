
-- PROJECT: DIGITAL VOTING AND ELECTION SYSTEM
-- FILE: 01_inspect_source_data.sql
-- PURPOSE: Load, validate and store Rwanda 2024 national election results
-- AUTHOR: Umuhoza Chanisse | ID: 27769
-- SOURCE: National Electoral Commission (NEC), Rwanda 2024 Election Report

SET SERVEROUTPUT ON
SET FEEDBACK ON
SET VERIFY OFF

DECLARE
    v_load_id       NUMBER;
    v_pres_id       NUMBER;
    v_parl_id       NUMBER;
    v_loaded        NUMBER := 0;
    v_rejected      NUMBER := 0;
    v_existing      NUMBER;

BEGIN
    DBMS_OUTPUT.PUT_LINE('==========================================');
    DBMS_OUTPUT.PUT_LINE('RWANDA 2024 HISTORICAL DATA LOADING');
    DBMS_OUTPUT.PUT_LINE('==========================================');

    -- SAFETY CHECK: prevent duplicate loading
    SELECT COUNT(*)
    INTO v_existing
    FROM HIST_ELECTIONS
    WHERE ELECTION_YEAR = 2024;

    IF v_existing > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20050,
            '2024 historical election data already exists. Loading stopped.'
        );
    END IF;

    -- 1. CREATE DATA LOAD LOG
    INSERT INTO DATA_LOAD_LOG (
        SOURCE_NAME,
        LOAD_DATE,
        ROWS_LOADED,
        ROWS_REJECTED,
        LOAD_STATUS,
        DESCRIPTION
    )
    VALUES (
        'NEC Rwanda 2024 Election Report',
        SYSTIMESTAMP,
        0,
        0,
        'STARTED',
        'National presidential and parliamentary results'
    )
    RETURNING LOAD_ID INTO v_load_id;

    DBMS_OUTPUT.PUT_LINE('Load log created. ID: ' || v_load_id);

    -- 2. LOAD SOURCE DATA INTO STAGING TABLE

    -- Presidential results
    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PRES-001', '2024',
        'PRESIDENTIAL', 'NATIONAL',
        'Paul Kagame', 'RPF-Inkotanyi',
        '8822794', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PRES-002', '2024',
        'PRESIDENTIAL', 'NATIONAL',
        'Frank Habineza', 'DGPR',
        '44479', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PRES-003', '2024',
        'PRESIDENTIAL', 'NATIONAL',
        'Philippe Mpayimana', 'Independent',
        '28466', 'PENDING'
    );

    -- Parliamentary results
    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PARL-001', '2024',
        'PARLIAMENTARY', 'NATIONAL',
        'RPF-Inkotanyi', 'RPF-Inkotanyi',
        '6126433', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PARL-002', '2024',
        'PARLIAMENTARY', 'NATIONAL',
        'Liberal Party', 'PL',
        '770896', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PARL-003', '2024',
        'PARLIAMENTARY', 'NATIONAL',
        'Social Democratic Party', 'PSD',
        '767143', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PARL-004', '2024',
        'PARLIAMENTARY', 'NATIONAL',
        'Ideal Democratic Party', 'PDI',
        '410513', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PARL-005', '2024',
        'PARLIAMENTARY', 'NATIONAL',
        'Democratic Green Party', 'DGPR',
        '405893', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PARL-006', '2024',
        'PARLIAMENTARY', 'NATIONAL',
        'PS Imberakuri', 'PS Imberakuri',
        '401524', 'PENDING'
    );

    INSERT INTO STG_ELECTION_DATA (
        LOAD_ID, SOURCE_ROW_ID, RAW_ELECTION_YEAR,
        RAW_ELECTION_TYPE, RAW_DISTRICT,
        RAW_CANDIDATE_NAME, RAW_PARTY_NAME,
        RAW_VOTES, VALIDATION_STATUS
    )
    VALUES (
        v_load_id, 'PARL-007', '2024',
        'PARLIAMENTARY', 'NATIONAL',
        'Janvier Nsengiyumva', 'Independent',
        '19051', 'PENDING'
    );

    DBMS_OUTPUT.PUT_LINE('10 source records inserted into staging.');

    -- 3. VALIDATE AND CLEAN STAGING DATA
    UPDATE STG_ELECTION_DATA
    SET
        VALIDATION_STATUS =
            CASE
                WHEN REGEXP_LIKE(RAW_ELECTION_YEAR, '^[0-9]{4}$')
                 AND TO_NUMBER(RAW_ELECTION_YEAR)
                     BETWEEN 1900 AND 2100
                 AND UPPER(TRIM(RAW_ELECTION_TYPE))
                     IN ('PRESIDENTIAL', 'PARLIAMENTARY')
                 AND RAW_CANDIDATE_NAME IS NOT NULL
                 AND TRIM(RAW_CANDIDATE_NAME) IS NOT NULL
                 AND REGEXP_LIKE(TRIM(RAW_VOTES), '^[0-9]+$')
                THEN 'VALID'
                ELSE 'INVALID'
            END,

        ERROR_MESSAGE =
            CASE
                WHEN NOT REGEXP_LIKE(RAW_ELECTION_YEAR, '^[0-9]{4}$')
                    THEN 'Invalid election year'
                WHEN UPPER(TRIM(RAW_ELECTION_TYPE))
                     NOT IN ('PRESIDENTIAL', 'PARLIAMENTARY')
                    THEN 'Invalid election type'
                WHEN RAW_CANDIDATE_NAME IS NULL
                    THEN 'Missing candidate or party name'
                WHEN NOT REGEXP_LIKE(TRIM(RAW_VOTES), '^[0-9]+$')
                    THEN 'Invalid votes value'
                ELSE NULL
            END,

        PROCESSED_AT = SYSTIMESTAMP

    WHERE LOAD_ID = v_load_id;

    SELECT COUNT(*)
    INTO v_loaded
    FROM STG_ELECTION_DATA
    WHERE LOAD_ID = v_load_id
      AND VALIDATION_STATUS = 'VALID';

    SELECT COUNT(*)
    INTO v_rejected
    FROM STG_ELECTION_DATA
    WHERE LOAD_ID = v_load_id
      AND VALIDATION_STATUS = 'INVALID';

    DBMS_OUTPUT.PUT_LINE('Valid records: ' || v_loaded);
    DBMS_OUTPUT.PUT_LINE('Rejected records: ' || v_rejected);

    -- Stop if invalid records exist
    IF v_rejected > 0 THEN
        RAISE_APPLICATION_ERROR(
            -20051,
            'Some staging records failed validation.'
        );
    END IF;

    -- 4. CREATE HISTORICAL ELECTION RECORDS
    INSERT INTO HIST_ELECTIONS (
        ELECTION_NAME,
        ELECTION_YEAR,
        ELECTION_TYPE,
        SOURCE_NAME,
        SOURCE_REFERENCE,
        IMPORTED_AT
    )
    VALUES (
        'Rwanda 2024 Presidential Election',
        2024,
        'PRESIDENTIAL',
        'National Electoral Commission',
        'https://nec.gov.rw/wp-content/uploads/2025/02/RAPORO-YAMATORA-YA-PEREZIDA-WA-REPUBULIKA-NAYABADEPITE_2024.pdf',
        SYSTIMESTAMP
    )
    RETURNING HIST_ELECTION_ID INTO v_pres_id;

    INSERT INTO HIST_ELECTIONS (
        ELECTION_NAME,
        ELECTION_YEAR,
        ELECTION_TYPE,
        SOURCE_NAME,
        SOURCE_REFERENCE,
        IMPORTED_AT
    )
    VALUES (
        'Rwanda 2024 Parliamentary Election',
        2024,
        'PARLIAMENTARY',
        'National Electoral Commission',
        'https://nec.gov.rw/wp-content/uploads/2025/02/RAPORO-YAMATORA-YA-PEREZIDA-WA-REPUBULIKA-NAYABADEPITE_2024.pdf',
        SYSTIMESTAMP
    )
    RETURNING HIST_ELECTION_ID INTO v_parl_id;

    -- 5. TRANSFER VALIDATED RECORDS TO HISTORICAL RESULTS
    INSERT INTO HIST_ELECTION_RESULTS (
        HIST_ELECTION_ID,
        DISTRICT_ID,
        CONTEST_TYPE,
        CANDIDATE_NAME,
        PARTY_NAME,
        VOTES_RECEIVED,
        TOTAL_VALID_VOTES
    )
    SELECT
        CASE
            WHEN UPPER(TRIM(S.RAW_ELECTION_TYPE)) = 'PRESIDENTIAL'
                THEN v_pres_id
            ELSE v_parl_id
        END,
        NULL,
        UPPER(TRIM(S.RAW_ELECTION_TYPE)),
        TRIM(S.RAW_CANDIDATE_NAME),
        TRIM(S.RAW_PARTY_NAME),
        TO_NUMBER(TRIM(S.RAW_VOTES)),
        CASE
            WHEN UPPER(TRIM(S.RAW_ELECTION_TYPE)) = 'PRESIDENTIAL'
                THEN 8895739
            ELSE 8901453
        END
    FROM STG_ELECTION_DATA S
    WHERE S.LOAD_ID = v_load_id
      AND S.VALIDATION_STATUS = 'VALID';

    -- 6. UPDATE LOAD LOG
    UPDATE DATA_LOAD_LOG
    SET
        ROWS_LOADED = v_loaded,
        ROWS_REJECTED = v_rejected,
        LOAD_STATUS = 'COMPLETED',
        DESCRIPTION =
            '2024 national presidential and parliamentary results loaded'
    WHERE LOAD_ID = v_load_id;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('DATA LOADING COMPLETED SUCCESSFULLY');
    DBMS_OUTPUT.PUT_LINE('Presidential election ID: ' || v_pres_id);
    DBMS_OUTPUT.PUT_LINE('Parliamentary election ID: ' || v_parl_id);
    DBMS_OUTPUT.PUT_LINE('Records loaded: ' || v_loaded);
    DBMS_OUTPUT.PUT_LINE('Records rejected: ' || v_rejected);
    DBMS_OUTPUT.PUT_LINE('------------------------------------------');

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        DBMS_OUTPUT.PUT_LINE('DATA LOADING FAILED.');
        DBMS_OUTPUT.PUT_LINE('Error: ' || SQLERRM);
        RAISE;
END;
/

PROMPT
PROMPT ==========================================
PROMPT FINAL DATA VERIFICATION
PROMPT ==========================================

SELECT
    ELECTION_YEAR,
    ELECTION_TYPE,
    ELECTION_NAME
FROM HIST_ELECTIONS
WHERE ELECTION_YEAR = 2024
ORDER BY ELECTION_TYPE;

SELECT
    CONTEST_TYPE,
    CANDIDATE_NAME,
    PARTY_NAME,
    VOTES_RECEIVED,
    TOTAL_VALID_VOTES
FROM HIST_ELECTION_RESULTS
ORDER BY CONTEST_TYPE, VOTES_RECEIVED DESC;

SELECT
    LOAD_ID,
    SOURCE_NAME,
    ROWS_LOADED,
    ROWS_REJECTED,
    LOAD_STATUS
FROM DATA_LOAD_LOG
ORDER BY LOAD_ID DESC;

SELECT
    VALIDATION_STATUS,
    COUNT(*) AS TOTAL_RECORDS
FROM STG_ELECTION_DATA
GROUP BY VALIDATION_STATUS;


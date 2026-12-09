-- Name: ISIMBI KABERA Ghislaine | Student ID: 28036
-- Course: INSY 8311 Database Development with PL/SQL
-- Run as SOCIAL_28036 in XEPDB1.
-- Purpose: Validate staged tweets and preserve each rejected row and its reason.

CREATE OR REPLACE PROCEDURE clean_import (
    p_batch_id IN NUMBER
)
AS
    -- Read the raw tweets in the same order as the CSV.
    CURSOR c_staged_rows IS
        SELECT staging_id, raw_tweet_id, raw_created_at, raw_language,
               raw_likes, raw_retweets, raw_replies, raw_tweet_text
        FROM tweet_staging
        WHERE batch_id = p_batch_id
        ORDER BY source_row_number;

    TYPE t_staged_rows IS TABLE OF c_staged_rows%ROWTYPE;
    TYPE t_rejected_ids IS TABLE OF tweet_staging.staging_id%TYPE
        INDEX BY PLS_INTEGER;
    TYPE t_reasons IS TABLE OF import_rejections.rejection_reason%TYPE
        INDEX BY PLS_INTEGER;

    v_rows         t_staged_rows;
    v_rejected_ids t_rejected_ids;
    v_reasons      t_reasons;

    v_username app_users.oracle_username%TYPE :=
        SYS_CONTEXT('USERENV', 'SESSION_USER');
    v_role         app_users.role_code%TYPE;
    v_active       app_users.active_flag%TYPE;
    v_batch_status import_batches.batch_status%TYPE;
    v_language     tweet_staging.raw_language%TYPE;
    v_posted_at    tweets.posted_at%TYPE;
    v_tweet_id     tweets.tweet_id%TYPE;
    v_reason       import_rejections.rejection_reason%TYPE;
    v_loaded       PLS_INTEGER := 0;
    v_rejected     PLS_INTEGER := 0;
    v_reject_index PLS_INTEGER;

    -- A valid count contains only digits.
    FUNCTION valid_count(p_value VARCHAR2) RETURN BOOLEAN IS
    BEGIN
        RETURN p_value IS NOT NULL
            AND REGEXP_LIKE(p_value, '^[0-9]{1,38}$');
    END valid_count;
BEGIN
    -- Task 1: Save a point so a failed run can undo its own changes.
    SAVEPOINT before_clean_import;

    --Task 2: Check who is running the procedure.
    BEGIN
        SELECT role_code, active_flag
        INTO v_role, v_active
        FROM app_users
        WHERE oracle_username = v_username;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20013, 'Your Oracle login is not registered.');
    END;

    IF v_active = 'N' THEN
        RAISE_APPLICATION_ERROR(-20010, 'Your account is inactive.');
    END IF;

    IF v_role <> 'ADMIN' THEN
        RAISE_APPLICATION_ERROR(-20011, 'Only administrators can clean imports.');
    END IF;

    --Task 3: Lock the batch while processing it.
    BEGIN
        SELECT batch_status
        INTO v_batch_status
        FROM import_batches
        WHERE batch_id = p_batch_id
        FOR UPDATE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20012, 'Import batch does not exist.');
    END;

    IF v_batch_status <> 'APPROVED' THEN
        RAISE_APPLICATION_ERROR(-20012, 'Only an approved batch can be cleaned.');
    END IF;

  -- Task 4: Read the cursor in groups of up to 500 rows.
    OPEN c_staged_rows;

    LOOP
        -- Read up to 500 rows at once.
        FETCH c_staged_rows BULK COLLECT INTO v_rows LIMIT 500;
        EXIT WHEN v_rows.COUNT = 0;

        v_rejected_ids.DELETE;
        v_reasons.DELETE;

        FOR i IN 1 .. v_rows.COUNT LOOP
            v_reason := NULL;

        --Task 5: Check the ID, text, and engagement counts.
            IF TRIM(v_rows(i).raw_tweet_id) IS NULL
               OR NOT REGEXP_LIKE(
                   TRIM(v_rows(i).raw_tweet_id), '^[0-9]{1,30}$'
               ) THEN
                v_reason := 'Missing or invalid tweet ID';

            ELSIF v_rows(i).raw_tweet_text IS NULL
               OR DBMS_LOB.GETLENGTH(v_rows(i).raw_tweet_text) = 0 THEN
                v_reason := 'Missing tweet text';

            ELSIF NOT valid_count(v_rows(i).raw_likes)
               OR NOT valid_count(v_rows(i).raw_retweets)
               OR NOT valid_count(v_rows(i).raw_replies) THEN
                v_reason := 'Likes, retweets, and replies must be nonnegative whole numbers';

            ELSE
                -- Read the clock time from the first 19 characters.
                v_posted_at := TO_TIMESTAMP(
                    SUBSTR(v_rows(i).raw_created_at, 1, 19)
                        DEFAULT NULL ON CONVERSION ERROR,
                    'FXYYYY-MM-DD HH24:MI:SS'
                );

                IF v_posted_at IS NULL THEN
                    v_reason := 'Missing or invalid posting date and time';
                END IF;
            END IF;
            -- Task 6: Save a valid tweet and keep the first valid copy of an ID.
            IF v_reason IS NULL THEN
                v_tweet_id := TRIM(v_rows(i).raw_tweet_id);
                v_language := LOWER(TRIM(v_rows(i).raw_language));

                -- Use 'und' when the language is missing or too long.
                IF v_language IS NULL OR LENGTHB(v_language) > 20 THEN
                    v_language := 'und';
                END IF;

                BEGIN
                    INSERT INTO languages (language_code)
                    VALUES (v_language);
                EXCEPTION
                    WHEN DUP_VAL_ON_INDEX THEN
                        NULL; -- This language is already in the table.
                END;

                BEGIN
                    INSERT INTO tweets (
                        tweet_id, staging_id, language_code, posted_at,
                        tweet_text, likes_count, retweets_count, replies_count
                    ) VALUES (
                        v_tweet_id, v_rows(i).staging_id, v_language, v_posted_at,
                        v_rows(i).raw_tweet_text,
                        TO_NUMBER(v_rows(i).raw_likes),
                        TO_NUMBER(v_rows(i).raw_retweets),
                        TO_NUMBER(v_rows(i).raw_replies)
                    );

                    v_loaded := v_loaded + 1;
                EXCEPTION
                    WHEN DUP_VAL_ON_INDEX THEN
                        v_reason := 'Duplicate tweet ID';
                END;
            END IF;

            -- Remember rejected rows and their reasons for this group.
            IF v_reason IS NOT NULL THEN
                v_reject_index := v_rejected_ids.COUNT + 1;
                v_rejected_ids(v_reject_index) := v_rows(i).staging_id;
                v_reasons(v_reject_index) := v_reason;
                v_rejected := v_rejected + 1;
            END IF;
        END LOOP;

         -- Task 7: Use FORALL to save this group's rejections together.
        IF v_rejected_ids.COUNT > 0 THEN
            FORALL i IN 1 .. v_rejected_ids.COUNT
                INSERT INTO import_rejections (staging_id, rejection_reason)
                VALUES (v_rejected_ids(i), v_reasons(i));
        END IF;
    END LOOP;

    CLOSE c_staged_rows;

    -- Task 8: Mark the batch processed and audit its totals.
    UPDATE import_batches
    SET batch_status = 'PROCESSED'
    WHERE batch_id = p_batch_id;

    INSERT INTO audit_log (
        actor_username, action_name, record_reference, change_details
    ) VALUES (
        v_username, 'CLEAN_IMPORT', 'Batch ' || p_batch_id,
        'Loaded: ' || v_loaded || ', rejected: ' || v_rejected
    );

    DBMS_OUTPUT.PUT_LINE('Loaded: ' || v_loaded);
    DBMS_OUTPUT.PUT_LINE('Rejected: ' || v_rejected);
EXCEPTION
    WHEN OTHERS THEN
        IF c_staged_rows%ISOPEN THEN
            CLOSE c_staged_rows;
        END IF;

        ROLLBACK TO before_clean_import;
        RAISE;
END clean_import;
/

SHOW ERRORS PROCEDURE clean_import
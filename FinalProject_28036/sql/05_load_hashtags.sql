-- Name: ISIMBI KABERA Ghislaine | Student ID: 28036
-- Course: INSY 8311 Database Development with PL/SQL
-- Run as SOCIAL_28036 in XEPDB1.
-- Purpose: Link clean tweets to their hashtags without adding duplicate links.

CREATE OR REPLACE PROCEDURE load_hashtags (
    p_batch_id IN NUMBER
)
AS
    v_username VARCHAR2(128) := SYS_CONTEXT('USERENV', 'SESSION_USER');
    v_count NUMBER;
    v_tag VARCHAR2(32767);
    v_tag_id NUMBER;
    v_position PLS_INTEGER;
    v_links NUMBER := 0;
BEGIN
    SAVEPOINT before_hashtags;

    --Task 1. Check that the caller is an active administrator.
    SELECT COUNT(*)
    INTO v_count
    FROM app_users
    WHERE oracle_username = v_username
      AND role_code = 'ADMIN'
      AND active_flag = 'Y';

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20011, 'An active administrator must load hashtags.');
    END IF;

    --Task 2. Check that the batch was cleaned.
    SELECT COUNT(*)
    INTO v_count
    FROM import_batches
    WHERE batch_id = p_batch_id
      AND batch_status = 'PROCESSED';

    IF v_count = 0 THEN
        RAISE_APPLICATION_ERROR(-20012, 'Choose a batch that has been cleaned.');
    END IF;

    --Task 3. Read the hashtag list for each clean tweet.
    FOR tweet_row IN (
        SELECT t.tweet_id, s.raw_hashtags
        FROM tweets t
        JOIN tweet_staging s ON s.staging_id = t.staging_id
        WHERE s.batch_id = p_batch_id
    ) LOOP
        v_position := 1;

        LOOP
            -- Find the next hashtag between single quotes.
            v_tag := LOWER(REGEXP_SUBSTR(
                tweet_row.raw_hashtags, q'~'([^']+)'~',
                1, v_position, NULL, 1
            ));

            EXIT WHEN v_tag IS NULL;

            IF LENGTH(v_tag) > 200 THEN
                RAISE_APPLICATION_ERROR(
                    -20014, 'Hashtag too long for tweet ' || tweet_row.tweet_id
                );
            END IF;

            -- Save the hashtag once and get its ID.
            BEGIN
                INSERT INTO hashtags (hashtag_text)
                VALUES (v_tag)
                RETURNING hashtag_id INTO v_tag_id;
            EXCEPTION
                WHEN DUP_VAL_ON_INDEX THEN
                    SELECT hashtag_id
                    INTO v_tag_id
                    FROM hashtags
                    WHERE hashtag_text = v_tag;
            END;

            -- Link the tweet and the hashtag once.
            BEGIN
                INSERT INTO tweet_hashtags (tweet_id, hashtag_id)
                VALUES (tweet_row.tweet_id, v_tag_id);

                v_links := v_links + 1;
            EXCEPTION
                WHEN DUP_VAL_ON_INDEX THEN
                    NULL; -- The link already exists.
            END;

            v_position := v_position + 1;
        END LOOP;
    END LOOP;

    --Task 4. Record who ran the procedure and how many links were added.
    INSERT INTO audit_log (
        actor_username, action_name, record_reference, change_details
    ) VALUES (
        v_username, 'LOAD_HASHTAGS', 'Batch ' || p_batch_id,
        'New links: ' || v_links
    );

    DBMS_OUTPUT.PUT_LINE('New tweet-hashtag links: ' || v_links);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK TO before_hashtags;
        RAISE;
END load_hashtags;
/

SHOW ERRORS PROCEDURE load_hashtags
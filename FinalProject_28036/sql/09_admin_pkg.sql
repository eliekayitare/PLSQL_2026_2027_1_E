-- Name: ISIMBI KABERA Ghislaine
-- Student ID: 28036
-- Course: INSY 8311 Database Development with PL/SQL
-- Purpose: Let active administrators view import results, manage user
--          access, and open a new import batch.

-- List the four actions that callers can use.
CREATE OR REPLACE PACKAGE admin_pkg AUTHID DEFINER AS
    PROCEDURE show_import(p_batch_id IN NUMBER);
    PROCEDURE show_batches;
    PROCEDURE show_history;
    PROCEDURE approve_batch(p_batch_id IN NUMBER);
    PROCEDURE clean_batch(p_batch_id IN NUMBER);
    PROCEDURE link_hashtags(p_batch_id IN NUMBER);

    PROCEDURE set_user_access(
        p_username IN VARCHAR2,
        p_role     IN VARCHAR2,
        p_active   IN VARCHAR2
    );

    PROCEDURE show_rejections(p_batch_id IN NUMBER);

    PROCEDURE start_import(
        p_source_file IN VARCHAR2,
        p_batch_id    OUT NUMBER
    );
        PROCEDURE stage_row(
        p_batch    IN NUMBER,
        p_row      IN NUMBER,
        p_id       IN VARCHAR2,
        p_created  IN VARCHAR2,
        p_language IN VARCHAR2,
        p_likes    IN VARCHAR2,
        p_retweets IN VARCHAR2,
        p_replies  IN VARCHAR2,
        p_text     IN CLOB,
        p_hashtags IN CLOB,
        p_raw      IN CLOB
    );
END admin_pkg;
/

CREATE OR REPLACE PACKAGE BODY admin_pkg AS

    -- Shared check: allow only a registered, active administrator.
    PROCEDURE require_admin IS
        v_role   app_users.role_code%TYPE;
        v_active app_users.active_flag%TYPE;
    BEGIN
        SELECT role_code, active_flag
        INTO v_role, v_active
        FROM app_users
        WHERE oracle_username = SYS_CONTEXT('USERENV', 'SESSION_USER');

        IF v_active = 'N' THEN
            RAISE_APPLICATION_ERROR(-20010, 'Your account is inactive.');
        END IF;

        IF v_role <> 'ADMIN' THEN
            RAISE_APPLICATION_ERROR(-20011, 'This action requires an administrator.');
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20013, 'Your Oracle login is not registered.');
    END require_admin;

    PROCEDURE show_batches IS
    BEGIN
        require_admin;
        FOR batch IN (
            SELECT batch_id, source_file, batch_status, staged_row_count
            FROM import_batches ORDER BY batch_id DESC FETCH FIRST 20 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE('Batch ' || batch.batch_id || ' | '
                || batch.source_file || ' | ' || batch.batch_status
                || ' | Staged: ' || batch.staged_row_count);
        END LOOP;
    END show_batches;

    PROCEDURE show_history IS
    BEGIN
        require_admin;
        FOR entry IN (
            SELECT action_time, actor_username, action_name, record_reference, change_details
            FROM audit_log ORDER BY audit_id DESC FETCH FIRST 30 ROWS ONLY
        ) LOOP
            DBMS_OUTPUT.PUT_LINE(TO_CHAR(entry.action_time, 'YYYY-MM-DD HH24:MI:SS')
                || ' | ' || entry.actor_username || ' | ' || entry.action_name
                || ' | ' || entry.record_reference || ' | ' || entry.change_details);
        END LOOP;
    END show_history;

    PROCEDURE approve_batch(p_batch_id IN NUMBER) IS
    BEGIN
        require_admin;
        approve_import(p_batch_id);
        DBMS_OUTPUT.PUT_LINE('Approved batch ' || p_batch_id);
    END approve_batch;

    PROCEDURE clean_batch(p_batch_id IN NUMBER) IS
    BEGIN
        require_admin;
        clean_import(p_batch_id);
    END clean_batch;

    PROCEDURE link_hashtags(p_batch_id IN NUMBER) IS
    BEGIN
        require_admin;
        load_hashtags(p_batch_id);
    END link_hashtags;

    -- Task 1: Count the staged, loaded, and rejected rows in one batch.
    PROCEDURE show_import(p_batch_id IN NUMBER) IS
        v_status   import_batches.batch_status%TYPE;
        v_staged   NUMBER;
        v_loaded   NUMBER;
        v_rejected NUMBER;
    BEGIN
        require_admin;

        -- LEFT JOIN lets an empty batch appear with counts of zero.
        SELECT b.batch_status,
               COUNT(s.staging_id),
               COUNT(t.tweet_id),
               COUNT(r.staging_id)
        INTO v_status, v_staged, v_loaded, v_rejected
        FROM import_batches b
        LEFT JOIN tweet_staging s ON s.batch_id = b.batch_id
        LEFT JOIN tweets t ON t.staging_id = s.staging_id
        LEFT JOIN import_rejections r ON r.staging_id = s.staging_id
        WHERE b.batch_id = p_batch_id
        GROUP BY b.batch_status;

        DBMS_OUTPUT.PUT_LINE('Batch ' || p_batch_id || ' | Status: ' || v_status);
        DBMS_OUTPUT.PUT_LINE('Staged: ' || v_staged);
        DBMS_OUTPUT.PUT_LINE('Loaded: ' || v_loaded);
        DBMS_OUTPUT.PUT_LINE('Rejected: ' || v_rejected);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20012, 'Import batch does not exist.');
    END show_import;

    -- Task 2: Register an existing Oracle login or change its app access.
    PROCEDURE set_user_access(
        p_username IN VARCHAR2,
        p_role     IN VARCHAR2,
        p_active   IN VARCHAR2
    ) IS
        v_username VARCHAR2(32767) := UPPER(TRIM(p_username));
        v_exists   NUMBER;
        v_old_role app_users.role_code%TYPE;
        v_old_flag app_users.active_flag%TYPE;
    BEGIN
        SAVEPOINT before_user_access;
        require_admin;

        -- Accept only the three project roles and the two account statuses.
        IF p_role IS NULL OR p_role NOT IN ('ADMIN', 'ANALYST', 'MANAGER')
           OR p_active IS NULL OR p_active NOT IN ('Y', 'N') THEN
            RAISE_APPLICATION_ERROR(
                -20040, 'Use ADMIN, ANALYST or MANAGER and Y or N.'
            );
        END IF;

        IF v_username = 'SOCIAL_28036'
           AND (p_role <> 'ADMIN' OR p_active <> 'Y') THEN
            RAISE_APPLICATION_ERROR(
                -20041, 'The owner must remain an active administrator.'
            );
        END IF;

        SELECT COUNT(*) INTO v_exists
        FROM all_users
        WHERE username = v_username;

        IF v_exists = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20042, 'Create the Oracle login before registering it.'
            );
        END IF;

        -- Save the old settings for the audit log, then update the user.
        -- If the login has no app record yet, insert one.
        BEGIN
            SELECT role_code, active_flag
            INTO v_old_role, v_old_flag
            FROM app_users
            WHERE oracle_username = v_username
            FOR UPDATE;

            UPDATE app_users
            SET role_code = p_role,
                active_flag = p_active
            WHERE oracle_username = v_username;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                INSERT INTO app_users (oracle_username, role_code, active_flag)
                VALUES (v_username, p_role, p_active);
        END;

        INSERT INTO audit_log (
            actor_username, action_name, record_reference, change_details
        ) VALUES (
            SYS_CONTEXT('USERENV', 'SESSION_USER'),
            'SET_USER_ACCESS',
            SUBSTR(v_username, 1, 100),
            'User: ' || v_username
            || ' | Old role: ' || NVL(v_old_role, 'unregistered')
            || ' | Old active: ' || NVL(v_old_flag, '-')
            || ' | New role: ' || p_role
            || ' | New active: ' || p_active
        );
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO before_user_access;
            RAISE;
    END set_user_access;

    -- Task 3: Show the CSV row number, raw tweet ID, and rejection reason.
    PROCEDURE show_rejections(p_batch_id IN NUMBER) IS
        v_count NUMBER := 0;
    BEGIN
        require_admin;

        FOR rejected_row IN (
            SELECT s.source_row_number, s.raw_tweet_id, r.rejection_reason
            FROM import_rejections r
            JOIN tweet_staging s ON s.staging_id = r.staging_id
            WHERE s.batch_id = p_batch_id
            ORDER BY s.source_row_number
        ) LOOP
            v_count := v_count + 1;

            DBMS_OUTPUT.PUT_LINE(
                'CSV row ' || rejected_row.source_row_number
                || ' | Tweet ID: ' || NVL(rejected_row.raw_tweet_id, '(missing)')
                || ' | Reason: ' || rejected_row.rejection_reason
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('Total rejected rows: ' || v_count);
    END show_rejections;

    -- Task 4: Open a pending batch and return its ID to the caller.
    PROCEDURE start_import(
        p_source_file IN VARCHAR2,
        p_batch_id    OUT NUMBER
    ) IS
    BEGIN
        SAVEPOINT before_start_import;
        require_admin;

        IF TRIM(p_source_file) IS NULL OR LENGTHB(TRIM(p_source_file)) > 255 THEN
            RAISE_APPLICATION_ERROR(-20043, 'Enter a CSV filename of at most 255 bytes.');
        END IF;

        -- Oracle assigns the batch ID and sets the initial status to PENDING.
        INSERT INTO import_batches (source_file, source_url)
        VALUES (TRIM(p_source_file), 'https://doi.org/10.7910/DVN/NHLEJL')
        RETURNING batch_id INTO p_batch_id;

        INSERT INTO audit_log (
            actor_username, action_name, record_reference, change_details
        ) VALUES (
            SYS_CONTEXT('USERENV', 'SESSION_USER'),
            'START_IMPORT',
            'Batch ' || p_batch_id,
            'Opened pending batch for ' || TRIM(p_source_file)
        );
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK TO before_start_import;
            RAISE;
    END start_import;

        -- Task 5: Keep the raw CSV values in staging for later validation.
    PROCEDURE stage_row(
        p_batch    IN NUMBER,
        p_row      IN NUMBER,
        p_id       IN VARCHAR2,
        p_created  IN VARCHAR2,
        p_language IN VARCHAR2,
        p_likes    IN VARCHAR2,
        p_retweets IN VARCHAR2,
        p_replies  IN VARCHAR2,
        p_text     IN CLOB,
        p_hashtags IN CLOB,
        p_raw      IN CLOB
    ) IS
        v_status import_batches.batch_status%TYPE;
    BEGIN
        require_admin;

        -- Lock the batch so it cannot be approved while this row is loading.
        SELECT batch_status
        INTO v_status
        FROM import_batches
        WHERE batch_id = p_batch
        FOR UPDATE;

        IF v_status <> 'PENDING' THEN
            RAISE_APPLICATION_ERROR(-20044, 'Only pending batches can receive raw rows.');
        END IF;

        IF p_row IS NULL OR p_row < 1 OR p_row <> TRUNC(p_row) THEN
            RAISE_APPLICATION_ERROR(-20045, 'The CSV row number must be a positive integer.');
        END IF;

        INSERT INTO tweet_staging (
            batch_id, source_row_number, raw_tweet_id, raw_created_at,
            raw_language, raw_likes, raw_retweets, raw_replies,
            raw_tweet_text, raw_hashtags, raw_record
        ) VALUES (
            p_batch, p_row, p_id, p_created,
            p_language, p_likes, p_retweets, p_replies,
            p_text, p_hashtags, p_raw
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20012, 'Import batch does not exist.');
    END stage_row;

END admin_pkg;
/

SHOW ERRORS PACKAGE admin_pkg
SHOW ERRORS PACKAGE BODY admin_pkg

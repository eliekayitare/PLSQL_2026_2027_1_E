-- =====================================================================
-- Script  : 06_triggers.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (after 05)
-- Purpose : automatic actions. Each trigger reacts to a real event.
--
--  #  Trigger                     Event                       Automatic action
--  1  trg_rating_block_invalid    BEFORE INSERT ratings       BLOCKS archived / unreleased movies (R4)
--  2  trg_rating_status           BEFORE INSERT/UPDATE rating CALCULATES status (R5), edit_count (R2), rated_at
--  3  trg_rating_stats            AFTER  INSERT/UPDATE/DELETE UPDATES movie rating_count and avg_rating
--  4  trg_rating_alert            AFTER  INSERT/UPDATE        CREATES an alert for a suspicious rating (R5)
--  5  trg_rating_prediction_gap   AFTER  INSERT ratings       CREATES an alert when the rating misses the prediction
--  6  trg_audit_ratings           AFTER  INSERT/UPDATE/DELETE writes who / what / when to AUDIT_LOG
--  7  trg_audit_users             AFTER  INSERT/UPDATE/DELETE writes the history of accounts and roles
--  8  trg_audit_movies            AFTER  INSERT/UPDATE        writes the history of new / archived movies
--  9  trg_audit_immutable         BEFORE UPDATE/DELETE        BLOCKS any change of the audit log
--
-- While pkg_load runs (pkg_security.is_bulk_load), the row triggers 1-8 step
-- aside: the load validates the rows itself and recalculates the statistics
-- once at the end, and it writes ONE audit row for the whole run.
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ---------------------------------------------------------
-- 1. BLOCKING trigger (R4): even a direct INSERT cannot rate an archived or unreleased movie
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_rating_block_invalid
BEFORE INSERT ON ratings
FOR EACH ROW
DECLARE
  v_status movies.status%TYPE;
  v_rel    movies.release_date%TYPE;
  v_title  movies.title%TYPE;
BEGIN
  IF pkg_security.is_bulk_load THEN
    RETURN;
  END IF;
  SELECT status, release_date, title INTO v_status, v_rel, v_title
    FROM movies WHERE movie_id = :NEW.movie_id;
  IF v_status = 'ARCHIVED' THEN
    RAISE_APPLICATION_ERROR(-20013, '"' || v_title || '" is archived and cannot be rated (rule R4).');
  ELSIF v_rel > TRUNC(SYSDATE) THEN
    RAISE_APPLICATION_ERROR(-20014, '"' || v_title || '" is not released yet. It cannot be rated (rule R4).');
  END IF;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    NULL;      -- unknown movie: the foreign key reports it
END trg_rating_block_invalid;
/

-- ---------------------------------------------------------
-- 2. CALCULATED FIELDS: status (R5), edit_count and rated_at (R2)
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_rating_status
BEFORE INSERT OR UPDATE OF rating ON ratings
FOR EACH ROW
BEGIN
  IF pkg_security.is_bulk_load THEN
    RETURN;
  END IF;
  IF INSERTING THEN
    :NEW.rated_at   := SYSDATE;
    :NEW.edit_count := 0;
    :NEW.status     := pkg_rules.fn_classify_rating(:NEW.movie_id, :NEW.rating);
  ELSIF :NEW.rating <> :OLD.rating THEN
    IF :OLD.edit_count >= pkg_rules.c_max_edits THEN
      RAISE_APPLICATION_ERROR(-20016, 'Edit limit reached: a rating can be changed at most '
                                      || pkg_rules.c_max_edits || ' times (rule R2).');
    END IF;
    :NEW.edit_count := :OLD.edit_count + 1;
    :NEW.rated_at   := SYSDATE;
    :NEW.status     := pkg_rules.fn_classify_rating(:NEW.movie_id, :NEW.rating);
  END IF;
END trg_rating_status;
/

-- ---------------------------------------------------------
-- 3. UPDATING trigger (compound): keeps movies.rating_count / avg_rating correct.
--    Only APPROVED ratings count. The row section collects the movie ids, the
--    statement section recalculates them (a row trigger may not read RATINGS).
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_rating_stats
FOR INSERT OR UPDATE OR DELETE ON ratings
COMPOUND TRIGGER
  TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
  g_ids t_ids;

  AFTER EACH ROW IS
  BEGIN
    IF pkg_security.is_bulk_load THEN
      RETURN;
    END IF;
    IF INSERTING OR UPDATING THEN
      g_ids(:NEW.movie_id) := 1;
    END IF;
    IF DELETING OR UPDATING THEN
      g_ids(:OLD.movie_id) := 1;
    END IF;
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_id PLS_INTEGER;
  BEGIN
    v_id := g_ids.FIRST;
    WHILE v_id IS NOT NULL LOOP
      UPDATE movies m
         SET (m.rating_count, m.avg_rating) =
             (SELECT COUNT(*), ROUND(AVG(r.rating), 2)
                FROM ratings r
               WHERE r.movie_id = m.movie_id AND r.status = 'APPROVED')
       WHERE m.movie_id = v_id;
      v_id := g_ids.NEXT(v_id);
    END LOOP;
    g_ids.DELETE;
  END AFTER STATEMENT;
END trg_rating_stats;
/

-- ---------------------------------------------------------
-- 4. ALERT: a rating that is held for review creates an alert for the moderators
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_rating_alert
AFTER INSERT OR UPDATE ON ratings
FOR EACH ROW
WHEN (NEW.status = 'PENDING_REVIEW')
BEGIN
  IF pkg_security.is_bulk_load THEN
    RETURN;
  END IF;
  IF INSERTING OR :OLD.status <> 'PENDING_REVIEW' OR :OLD.rating <> :NEW.rating THEN
    INSERT INTO alerts (alert_type, movie_id, rating_id, message)
    VALUES ('SUSPICIOUS_RATING', :NEW.movie_id, :NEW.rating_id,
            'Rating ' || :NEW.rating || ' is far from the movie average. Held for review (rule R5).');
  END IF;
END trg_rating_alert;
/

-- ---------------------------------------------------------
-- 5. ALERT from the prediction: the system recommended / predicted a rating
--    and the viewer gave a very different one
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_rating_prediction_gap
AFTER INSERT ON ratings
FOR EACH ROW
WHEN (NEW.source = 'APP')
DECLARE
  v_pred NUMBER;
BEGIN
  IF pkg_security.is_bulk_load THEN
    RETURN;
  END IF;
  v_pred := pkg_predictions.fn_predicted(:NEW.viewer_id, :NEW.movie_id);
  IF v_pred IS NOT NULL AND ABS(:NEW.rating - v_pred) >= pkg_rules.c_gap_alert_stars THEN
    INSERT INTO alerts (alert_type, movie_id, rating_id, message)
    VALUES ('PREDICTION_GAP', :NEW.movie_id, :NEW.rating_id,
            'Rating ' || :NEW.rating || ' is ' || TO_CHAR(ABS(:NEW.rating - v_pred), 'FM0.0')
            || ' stars away from the predicted ' || TO_CHAR(v_pred, 'FM0.00') || '.');
  END IF;
END trg_rating_prediction_gap;
/

-- ---------------------------------------------------------
-- 6. HISTORY of ratings (who did what, old and new value, when)
--    A moderator decision is written as APPROVE or REJECT.
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_ratings
AFTER INSERT OR UPDATE OR DELETE ON ratings
FOR EACH ROW
DECLARE
  v_action audit_log.action%TYPE;
BEGIN
  IF pkg_security.is_bulk_load THEN
    RETURN;
  END IF;
  IF INSERTING THEN
    INSERT INTO audit_log (app_user, action, table_name, record_id, new_value)
    VALUES (pkg_security.current_user_name, 'INSERT', 'RATINGS', :NEW.rating_id,
            'viewer ' || :NEW.viewer_id || ', movie ' || :NEW.movie_id
            || ', rating ' || :NEW.rating || ', status ' || :NEW.status);
  ELSIF UPDATING THEN
    v_action := 'UPDATE';
    IF :OLD.status = 'PENDING_REVIEW' AND :NEW.status = 'APPROVED' THEN
      v_action := 'APPROVE';
    ELSIF :OLD.status = 'PENDING_REVIEW' AND :NEW.status = 'REJECTED' THEN
      v_action := 'REJECT';
    END IF;
    INSERT INTO audit_log (app_user, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.current_user_name, v_action, 'RATINGS', :NEW.rating_id,
            'rating ' || :OLD.rating || ', status ' || :OLD.status,
            'rating ' || :NEW.rating || ', status ' || :NEW.status);
  ELSE
    INSERT INTO audit_log (app_user, action, table_name, record_id, old_value)
    VALUES (pkg_security.current_user_name, 'DELETE', 'RATINGS', :OLD.rating_id,
            'viewer ' || :OLD.viewer_id || ', movie ' || :OLD.movie_id
            || ', rating ' || :OLD.rating || ', status ' || :OLD.status);
  END IF;
END trg_audit_ratings;
/

-- ---------------------------------------------------------
-- 7. HISTORY of accounts (new account, role change, ACTIVE / INACTIVE)
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_users
AFTER INSERT OR UPDATE OR DELETE ON app_users
FOR EACH ROW
BEGIN
  IF INSERTING THEN
    INSERT INTO audit_log (app_user, action, table_name, record_id, new_value)
    VALUES (pkg_security.current_user_name, 'INSERT', 'APP_USERS', :NEW.app_user_id,
            :NEW.username || ', role ' || :NEW.role_code || ', status ' || :NEW.status);
  ELSIF UPDATING THEN
    INSERT INTO audit_log (app_user, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.current_user_name, 'UPDATE', 'APP_USERS', :NEW.app_user_id,
            :OLD.username || ', role ' || :OLD.role_code || ', status ' || :OLD.status
            || ', viewer ' || NVL(TO_CHAR(:OLD.viewer_id), '-'),
            :NEW.username || ', role ' || :NEW.role_code || ', status ' || :NEW.status
            || ', viewer ' || NVL(TO_CHAR(:NEW.viewer_id), '-'));
  ELSE
    INSERT INTO audit_log (app_user, action, table_name, record_id, old_value)
    VALUES (pkg_security.current_user_name, 'DELETE', 'APP_USERS', :OLD.app_user_id,
            :OLD.username || ', role ' || :OLD.role_code);
  END IF;
END trg_audit_users;
/

-- ---------------------------------------------------------
-- 8. HISTORY of the catalogue (added or archived movies). The statistics trigger
--    changes only rating_count / avg_rating, so UPDATE OF status, title ignores it.
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_movies
AFTER INSERT OR UPDATE OF status, title ON movies
FOR EACH ROW
BEGIN
  IF pkg_security.is_bulk_load THEN
    RETURN;
  END IF;
  IF INSERTING THEN
    INSERT INTO audit_log (app_user, action, table_name, record_id, new_value)
    VALUES (pkg_security.current_user_name, 'INSERT', 'MOVIES', :NEW.movie_id,
            SUBSTR(:NEW.title, 1, 100) || ', status ' || :NEW.status);
  ELSE
    INSERT INTO audit_log (app_user, action, table_name, record_id, old_value, new_value)
    VALUES (pkg_security.current_user_name, 'UPDATE', 'MOVIES', :NEW.movie_id,
            SUBSTR(:OLD.title, 1, 100) || ', status ' || :OLD.status,
            SUBSTR(:NEW.title, 1, 100) || ', status ' || :NEW.status);
  END IF;
END trg_audit_movies;
/

-- ---------------------------------------------------------
-- 9. IMMUTABLE audit trail: nobody can change or delete a history row
-- ---------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_audit_immutable
BEFORE UPDATE OR DELETE ON audit_log
BEGIN
  RAISE_APPLICATION_ERROR(-20051, 'The audit log is immutable: its rows cannot be changed or deleted.');
END trg_audit_immutable;
/

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors ORDER BY name, type, sequence;

PROMPT === Triggers (expect 9, all ENABLED) ===
SELECT trigger_name, triggering_event, table_name, status
  FROM user_triggers ORDER BY table_name, trigger_name;

-- =====================================================================
-- Script  : 05_business_packages.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (after 03 and 04)
-- Purpose : one package per user role. EVERY procedure starts with
--           pkg_security.check_access (rule R3), so a role or an inactive
--           account is stopped before anything else happens.
--
--   pkg_viewer      VIEWER / MODERATOR : rate, edit, watchlist, top list, recommendations
--   pkg_curator     CURATOR            : add and archive movies
--   pkg_moderator   MODERATOR          : review suspicious ratings
--   pkg_admin       ADMIN              : users, roles, audit report
--   pkg_predictions ADMIN (Python)     : store predictions, read them back
--
-- Business rules (R1-R8)
--   R1  a rating is a whole number from 1 to 5
--   R2  one rating per viewer and movie; it can be changed at most 3 times
--   R3  only an ACTIVE account whose role allows the action can act
--   R4  archived and not-yet-released movies cannot be rated
--   R5  a rating 2 or more stars away from the movie average (movies with
--       20+ ratings) is held PENDING_REVIEW and does not count until a moderator decides
--   R6  a movie is ranked in top lists only from 10 approved ratings
--   R7  only a moderator decides, only on PENDING_REVIEW ratings, never on his or her own
--   R8  a new movie needs a title (max 200), a release year 1900..now+2 and known genres
--
-- No COMMIT or ROLLBACK inside these procedures: the caller decides.
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================================
-- PACKAGE pkg_predictions  (written by the Python notebook through PL/SQL)
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_predictions AS
  PROCEDURE clear_method (p_user_id IN NUMBER, p_method IN VARCHAR2);
  PROCEDURE save_prediction (p_user_id IN NUMBER, p_viewer_id IN NUMBER, p_movie_id IN NUMBER,
                             p_method IN VARCHAR2, p_value IN NUMBER);
  PROCEDURE save_eval (p_user_id IN NUMBER, p_method IN VARCHAR2, p_n_test IN NUMBER,
                       p_rmse IN NUMBER, p_mae IN NUMBER, p_note IN VARCHAR2);
  -- marks the method with the lower RMSE as the one the system uses
  PROCEDURE choose_best (p_user_id IN NUMBER);
  -- stored prediction of the chosen method (NULL if none)
  FUNCTION fn_predicted (p_viewer_id IN NUMBER, p_movie_id IN NUMBER) RETURN NUMBER;
END pkg_predictions;
/

CREATE OR REPLACE PACKAGE BODY pkg_predictions AS
  PROCEDURE clear_method (p_user_id IN NUMBER, p_method IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'LOAD_PREDICTIONS');
    DELETE FROM predictions WHERE method = p_method;
  END clear_method;

  PROCEDURE save_prediction (p_user_id IN NUMBER, p_viewer_id IN NUMBER, p_movie_id IN NUMBER,
                             p_method IN VARCHAR2, p_value IN NUMBER) IS
    v_value NUMBER := ROUND(LEAST(5, GREATEST(1, p_value)), 2);   -- always inside 1..5
  BEGIN
    pkg_security.check_access(p_user_id, 'LOAD_PREDICTIONS');
    MERGE INTO predictions p
    USING (SELECT p_viewer_id AS v, p_movie_id AS m, p_method AS me FROM dual) s
       ON (p.viewer_id = s.v AND p.movie_id = s.m AND p.method = s.me)
     WHEN MATCHED THEN
       UPDATE SET p.predicted_rating = v_value, p.created_at = SYSDATE
     WHEN NOT MATCHED THEN
       INSERT (viewer_id, movie_id, method, predicted_rating)
       VALUES (s.v, s.m, s.me, v_value);
  END save_prediction;

  PROCEDURE save_eval (p_user_id IN NUMBER, p_method IN VARCHAR2, p_n_test IN NUMBER,
                       p_rmse IN NUMBER, p_mae IN NUMBER, p_note IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_user_id, 'LOAD_PREDICTIONS');
    MERGE INTO prediction_eval e
    USING (SELECT p_method AS me FROM dual) s
       ON (e.method = s.me)
     WHEN MATCHED THEN
       UPDATE SET e.n_test = p_n_test, e.rmse = p_rmse, e.mae = p_mae,
                  e.split_note = SUBSTR(p_note, 1, 200), e.chosen = 'N', e.evaluated_at = SYSDATE
     WHEN NOT MATCHED THEN
       INSERT (method, n_test, rmse, mae, split_note)
       VALUES (s.me, p_n_test, p_rmse, p_mae, SUBSTR(p_note, 1, 200));
  END save_eval;

  PROCEDURE choose_best (p_user_id IN NUMBER) IS
    v_best prediction_eval.method%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'LOAD_PREDICTIONS');
    SELECT method INTO v_best FROM prediction_eval ORDER BY rmse, mae FETCH FIRST 1 ROW ONLY;
    UPDATE prediction_eval SET chosen = 'N';
    UPDATE prediction_eval SET chosen = 'Y' WHERE method = v_best;
    DBMS_OUTPUT.PUT_LINE('Method used by the system: ' || v_best || ' (lowest RMSE)');
  END choose_best;

  FUNCTION fn_predicted (p_viewer_id IN NUMBER, p_movie_id IN NUMBER) RETURN NUMBER IS
    v_val predictions.predicted_rating%TYPE;
  BEGIN
    SELECT p.predicted_rating INTO v_val
      FROM predictions p JOIN prediction_eval e ON e.method = p.method AND e.chosen = 'Y'
     WHERE p.viewer_id = p_viewer_id AND p.movie_id = p_movie_id;
    RETURN v_val;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END fn_predicted;
END pkg_predictions;
/

-- ===========================================================
-- PACKAGE pkg_viewer
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_viewer AS
  PROCEDURE rate_movie (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_rating IN NUMBER,
                        p_message OUT VARCHAR2);
  PROCEDURE edit_rating (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_new_rating IN NUMBER,
                         p_message OUT VARCHAR2);
  PROCEDURE add_to_watchlist (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_message OUT VARCHAR2);
  PROCEDURE top_movies (p_user_id IN NUMBER, p_n IN NUMBER DEFAULT 10, p_genre IN VARCHAR2 DEFAULT NULL);
  PROCEDURE show_recommendations (p_user_id IN NUMBER, p_n IN NUMBER DEFAULT 5);
  FUNCTION  recommendations (p_user_id IN NUMBER, p_n IN NUMBER DEFAULT 5) RETURN SYS_REFCURSOR;
END pkg_viewer;
/

CREATE OR REPLACE PACKAGE BODY pkg_viewer AS

  -- R1: one place for the rating check
  PROCEDURE check_rating_value (p_rating IN NUMBER) IS
  BEGIN
    IF p_rating IS NULL
       OR p_rating <> TRUNC(p_rating)
       OR p_rating NOT BETWEEN pkg_rules.c_min_rating AND pkg_rules.c_max_rating THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_rating,
        'Rating ' || NVL(TO_CHAR(p_rating), 'NULL') || ' is not valid. '
        || 'A rating is a whole number from ' || pkg_rules.c_min_rating
        || ' to ' || pkg_rules.c_max_rating || ' (rule R1).');
    END IF;
  END check_rating_value;

  PROCEDURE rate_movie (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_rating IN NUMBER,
                        p_message OUT VARCHAR2)
  IS
    v_viewer ratings.viewer_id%TYPE;
    v_movie  movies%ROWTYPE;
    v_cnt    NUMBER;
    v_id     ratings.rating_id%TYPE;
    v_status ratings.status%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'RATE_MOVIE');                       -- R3
    v_viewer := pkg_security.viewer_of(p_user_id);
    check_rating_value(p_rating);                                             -- R1

    BEGIN
      SELECT * INTO v_movie FROM movies WHERE movie_id = p_movie_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_movie_not_found,
          'Movie ' || NVL(TO_CHAR(p_movie_id), 'NULL') || ' does not exist.');
    END;

    IF v_movie.status = 'ARCHIVED' THEN                                       -- R4
      RAISE_APPLICATION_ERROR(pkg_errors.c_movie_archived,
        '"' || v_movie.title || '" is archived and cannot be rated (rule R4).');
    END IF;
    IF v_movie.release_date > TRUNC(SYSDATE) THEN                             -- R4
      RAISE_APPLICATION_ERROR(pkg_errors.c_movie_unreleased,
        '"' || v_movie.title || '" is not released yet (' || TO_CHAR(v_movie.release_date, 'DD-MON-YYYY')
        || '). It cannot be rated (rule R4).');
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM ratings WHERE viewer_id = v_viewer AND movie_id = p_movie_id;
    IF v_cnt > 0 THEN                                                         -- R2
      RAISE_APPLICATION_ERROR(pkg_errors.c_already_rated,
        'You already rated "' || v_movie.title || '". Use edit_rating to change it (rule R2).');
    END IF;

    -- status (R5), rated_at and edit_count are filled by trigger TRG_RATING_STATUS
    INSERT INTO ratings (viewer_id, movie_id, rating, source)
    VALUES (v_viewer, p_movie_id, p_rating, 'APP')
    RETURNING rating_id, status INTO v_id, v_status;

    p_message := 'Rating saved (id ' || v_id || '). Status: ' || v_status || '.';
    IF v_status = 'PENDING_REVIEW' THEN
      p_message := p_message || ' It is far from the average of the movie, so a moderator must approve it (rule R5).';
    END IF;
  END rate_movie;

  PROCEDURE edit_rating (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_new_rating IN NUMBER,
                         p_message OUT VARCHAR2)
  IS
    v_viewer ratings.viewer_id%TYPE;
    v_r      ratings%ROWTYPE;
    v_status ratings.status%TYPE;
    v_edits  ratings.edit_count%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'EDIT_RATING');                      -- R3
    v_viewer := pkg_security.viewer_of(p_user_id);
    check_rating_value(p_new_rating);                                         -- R1

    BEGIN
      SELECT * INTO v_r FROM ratings
       WHERE viewer_id = v_viewer AND movie_id = p_movie_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_rating_not_found,
          'You have not rated movie ' || p_movie_id || ' yet.');
    END;

    IF v_r.status = 'REJECTED' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_rating_locked,
        'This rating was rejected by a moderator and cannot be edited.');
    END IF;
    IF v_r.edit_count >= pkg_rules.c_max_edits THEN                           -- R2
      RAISE_APPLICATION_ERROR(pkg_errors.c_edit_limit,
        'Edit limit reached: a rating can be changed at most ' || pkg_rules.c_max_edits || ' times (rule R2).');
    END IF;
    IF v_r.rating = p_new_rating THEN
      p_message := 'No change: the rating is already ' || p_new_rating || '.';
      RETURN;
    END IF;

    -- edit_count, rated_at and status (R5) are updated by trigger TRG_RATING_STATUS
    UPDATE ratings SET rating = p_new_rating WHERE rating_id = v_r.rating_id
    RETURNING status, edit_count INTO v_status, v_edits;

    p_message := 'Rating changed from ' || v_r.rating || ' to ' || p_new_rating
                 || ' (edit ' || v_edits || ' of ' || pkg_rules.c_max_edits || '). Status: ' || v_status || '.';
  END edit_rating;

  PROCEDURE add_to_watchlist (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_message OUT VARCHAR2)
  IS
    v_viewer ratings.viewer_id%TYPE;
    v_title  movies.title%TYPE;
    v_status movies.status%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'WATCHLIST');
    v_viewer := pkg_security.viewer_of(p_user_id);
    BEGIN
      SELECT title, status INTO v_title, v_status FROM movies WHERE movie_id = p_movie_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_movie_not_found,
          'Movie ' || NVL(TO_CHAR(p_movie_id), 'NULL') || ' does not exist.');
    END;
    IF v_status = 'ARCHIVED' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_movie_archived,
        '"' || v_title || '" is archived and cannot be added to a watchlist.');
    END IF;
    BEGIN
      INSERT INTO watchlist (viewer_id, movie_id) VALUES (v_viewer, p_movie_id);
      p_message := '"' || v_title || '" added to your watchlist.';
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        p_message := '"' || v_title || '" is already on your watchlist.';
    END;
  END add_to_watchlist;

  PROCEDURE top_movies (p_user_id IN NUMBER, p_n IN NUMBER DEFAULT 10, p_genre IN VARCHAR2 DEFAULT NULL)
  IS
    -- explicit cursor with parameters; R6: only movies with enough ratings are ranked
    CURSOR c_top (cp_genre IN VARCHAR2, cp_n IN NUMBER) IS
      SELECT m.title, m.avg_rating, m.rating_count
        FROM movies m
       WHERE m.status = 'ACTIVE'
         AND m.rating_count >= pkg_rules.c_min_ratings_rank
         AND (cp_genre IS NULL
              OR EXISTS (SELECT 1 FROM movie_genres mg JOIN genres g ON g.genre_id = mg.genre_id
                          WHERE mg.movie_id = m.movie_id AND g.genre_name = cp_genre))
       ORDER BY m.avg_rating DESC, m.rating_count DESC, m.title
       FETCH FIRST cp_n ROWS ONLY;
    v_rank PLS_INTEGER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_TOP');
    DBMS_OUTPUT.PUT_LINE('TOP ' || p_n || ' MOVIES' || CASE WHEN p_genre IS NOT NULL THEN ' - ' || p_genre END
                         || ' (at least ' || pkg_rules.c_min_ratings_rank || ' ratings, rule R6)');
    DBMS_OUTPUT.PUT_LINE(RPAD('#', 4) || RPAD('Title', 52) || LPAD('Avg', 6) || LPAD('Ratings', 9));
    FOR r IN c_top(p_genre, p_n) LOOP
      v_rank := v_rank + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(v_rank, 4) || RPAD(SUBSTR(r.title, 1, 50), 52)
                           || LPAD(TO_CHAR(r.avg_rating, 'FM0.00'), 6) || LPAD(r.rating_count, 9));
    END LOOP;
    IF v_rank = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No movie matches (check the genre name).');
    END IF;
  END top_movies;

  PROCEDURE show_recommendations (p_user_id IN NUMBER, p_n IN NUMBER DEFAULT 5)
  IS
    v_viewer ratings.viewer_id%TYPE;
    v_rc     SYS_REFCURSOR;
    v_title  movies.title%TYPE;
    v_pred   predictions.predicted_rating%TYPE;
    v_i      PLS_INTEGER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_RECS');
    v_viewer := pkg_security.viewer_of(p_user_id);
    v_rc := recommendations(p_user_id, p_n);
    DBMS_OUTPUT.PUT_LINE('RECOMMENDED FOR YOU (predicted rating)');
    LOOP
      FETCH v_rc INTO v_title, v_pred;
      EXIT WHEN v_rc%NOTFOUND;
      v_i := v_i + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(v_i, 4) || RPAD(SUBSTR(v_title, 1, 52), 54) || TO_CHAR(v_pred, 'FM0.00'));
    END LOOP;
    CLOSE v_rc;
    IF v_i = 0 THEN
      DBMS_OUTPUT.PUT_LINE('No recommendation stored for you yet (the prediction notebook must run first).');
    END IF;
  END show_recommendations;

  FUNCTION recommendations (p_user_id IN NUMBER, p_n IN NUMBER DEFAULT 5) RETURN SYS_REFCURSOR
  IS
    v_viewer ratings.viewer_id%TYPE;
    v_rc     SYS_REFCURSOR;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_RECS');
    v_viewer := pkg_security.viewer_of(p_user_id);
    OPEN v_rc FOR
      SELECT m.title, p.predicted_rating
        FROM predictions p
        JOIN prediction_eval e ON e.method = p.method AND e.chosen = 'Y'
        JOIN movies m          ON m.movie_id = p.movie_id
       WHERE p.viewer_id = v_viewer
         AND m.status = 'ACTIVE'
         AND NOT EXISTS (SELECT 1 FROM ratings r
                          WHERE r.viewer_id = p.viewer_id AND r.movie_id = p.movie_id)
       ORDER BY p.predicted_rating DESC, m.title
       FETCH FIRST p_n ROWS ONLY;
    RETURN v_rc;
  END recommendations;
END pkg_viewer;
/

-- ===========================================================
-- PACKAGE pkg_curator
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_curator AS
  -- p_genre_ids: comma separated genre ids, for example '1,5' (see table GENRES)
  PROCEDURE add_movie (p_user_id IN NUMBER, p_title IN VARCHAR2, p_release_date IN DATE,
                       p_genre_ids IN VARCHAR2, p_movie_id OUT NUMBER, p_message OUT VARCHAR2);
  PROCEDURE archive_movie (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_message OUT VARCHAR2);
END pkg_curator;
/

CREATE OR REPLACE PACKAGE BODY pkg_curator AS
  TYPE t_ids IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  PROCEDURE add_movie (p_user_id IN NUMBER, p_title IN VARCHAR2, p_release_date IN DATE,
                       p_genre_ids IN VARCHAR2, p_movie_id OUT NUMBER, p_message OUT VARCHAR2)
  IS
    v_title VARCHAR2(300) := TRIM(p_title);
    v_n     PLS_INTEGER;
    v_txt   VARCHAR2(40);
    v_cnt   NUMBER;
    v_ids   t_ids;
  BEGIN
    pkg_security.check_access(p_user_id, 'ADD_MOVIE');                        -- R3

    IF v_title IS NULL OR LENGTH(v_title) > 200 THEN                          -- R8
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_movie_data,
        'A movie needs a title of 1 to 200 characters (rule R8).');
    END IF;
    IF p_release_date IS NULL
       OR EXTRACT(YEAR FROM p_release_date) < 1900
       OR EXTRACT(YEAR FROM p_release_date) > EXTRACT(YEAR FROM SYSDATE) + 2 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_movie_data,
        'The release date must be between the year 1900 and ' || (EXTRACT(YEAR FROM SYSDATE) + 2) || ' (rule R8).');
    END IF;

    v_n := NVL(REGEXP_COUNT(p_genre_ids, '[^,]+'), 0);
    IF v_n = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_movie_data,
        'Give at least one genre id, for example ''1,5'' (rule R8).');
    END IF;
    FOR i IN 1 .. v_n LOOP
      v_txt := TRIM(REGEXP_SUBSTR(p_genre_ids, '[^,]+', 1, i));
      IF v_txt IS NULL OR NOT REGEXP_LIKE(v_txt, '^[0-9]+$') THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_bad_movie_data,
          '"' || v_txt || '" is not a genre id (rule R8).');
      END IF;
      v_ids(i) := TO_NUMBER(v_txt);
      SELECT COUNT(*) INTO v_cnt FROM genres WHERE genre_id = v_ids(i);
      IF v_cnt = 0 THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_bad_movie_data,
          'Genre id ' || v_ids(i) || ' does not exist (rule R8).');
      END IF;
    END LOOP;

    p_movie_id := movies_seq.NEXTVAL;
    INSERT INTO movies (movie_id, title, release_date)
    VALUES (p_movie_id, SUBSTR(v_title, 1, 200), p_release_date);
    FOR i IN 1 .. v_n LOOP
      BEGIN
        INSERT INTO movie_genres (movie_id, genre_id) VALUES (p_movie_id, v_ids(i));
      EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN NULL;          -- same genre id given twice
      END;
    END LOOP;
    p_message := 'Movie added (id ' || p_movie_id || '): ' || SUBSTR(v_title, 1, 200) || '.';
  END add_movie;

  PROCEDURE archive_movie (p_user_id IN NUMBER, p_movie_id IN NUMBER, p_message OUT VARCHAR2)
  IS
    v_title  movies.title%TYPE;
    v_status movies.status%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'ARCHIVE_MOVIE');                    -- R3
    BEGIN
      SELECT title, status INTO v_title, v_status FROM movies WHERE movie_id = p_movie_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_movie_not_found,
          'Movie ' || NVL(TO_CHAR(p_movie_id), 'NULL') || ' does not exist.');
    END;
    IF v_status = 'ARCHIVED' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_movie_is_archived,
        '"' || v_title || '" is already archived.');
    END IF;
    UPDATE movies SET status = 'ARCHIVED' WHERE movie_id = p_movie_id;
    p_message := '"' || v_title || '" archived. It can no longer be rated (rule R4).';
  END archive_movie;
END pkg_curator;
/

-- ===========================================================
-- PACKAGE pkg_moderator
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_moderator AS
  PROCEDURE list_pending (p_user_id IN NUMBER);
  PROCEDURE approve_rating (p_user_id IN NUMBER, p_rating_id IN NUMBER, p_note IN VARCHAR2,
                            p_message OUT VARCHAR2);
  PROCEDURE reject_rating  (p_user_id IN NUMBER, p_rating_id IN NUMBER, p_note IN VARCHAR2,
                            p_message OUT VARCHAR2);
END pkg_moderator;
/

CREATE OR REPLACE PACKAGE BODY pkg_moderator AS

  PROCEDURE decide (p_user_id IN NUMBER, p_rating_id IN NUMBER, p_decision IN VARCHAR2,
                    p_note IN VARCHAR2, p_message OUT VARCHAR2)
  IS
    v_r      ratings%ROWTYPE;
    v_title  movies.title%TYPE;
    v_mod_vw app_users.viewer_id%TYPE;
  BEGIN
    pkg_security.check_access(p_user_id, 'REVIEW_RATING');                    -- R3
    BEGIN
      SELECT * INTO v_r FROM ratings WHERE rating_id = p_rating_id FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_rating_not_found,
          'Rating ' || NVL(TO_CHAR(p_rating_id), 'NULL') || ' does not exist.');
    END;

    IF v_r.status <> 'PENDING_REVIEW' THEN                                    -- R7
      RAISE_APPLICATION_ERROR(pkg_errors.c_not_pending,
        'Rating ' || p_rating_id || ' is ' || v_r.status || ', not PENDING_REVIEW (rule R7).');
    END IF;
    v_mod_vw := pkg_security.viewer_of(p_user_id, FALSE);
    IF v_mod_vw IS NOT NULL AND v_mod_vw = v_r.viewer_id THEN                 -- R7
      RAISE_APPLICATION_ERROR(pkg_errors.c_own_rating,
        'You cannot review your own rating (rule R7).');
    END IF;

    INSERT INTO rating_reviews (rating_id, reviewed_by, decision, note)
    VALUES (p_rating_id, p_user_id, p_decision, SUBSTR(p_note, 1, 200));

    -- the statistics trigger recalculates the movie average; the audit trigger writes APPROVE / REJECT
    UPDATE ratings SET status = p_decision WHERE rating_id = p_rating_id;
    UPDATE alerts SET status = 'CLOSED' WHERE rating_id = p_rating_id AND status = 'OPEN';

    SELECT title INTO v_title FROM movies WHERE movie_id = v_r.movie_id;
    p_message := 'Rating ' || p_rating_id || ' (' || v_r.rating || ' stars for "' || v_title || '") '
                 || p_decision || '.';
  END decide;

  PROCEDURE list_pending (p_user_id IN NUMBER) IS
    n PLS_INTEGER := 0;
  BEGIN
    pkg_security.check_access(p_user_id, 'VIEW_PENDING');
    DBMS_OUTPUT.PUT_LINE('RATINGS WAITING FOR REVIEW');
    DBMS_OUTPUT.PUT_LINE(RPAD('Rating', 9) || RPAD('Viewer', 8) || RPAD('Movie', 42) || LPAD('Given', 6) || LPAD('Average', 9));
    FOR r IN (SELECT r.rating_id, r.viewer_id, m.title, r.rating, m.avg_rating
                FROM ratings r JOIN movies m ON m.movie_id = r.movie_id
               WHERE r.status = 'PENDING_REVIEW'
               ORDER BY r.rated_at, r.rating_id) LOOP
      n := n + 1;
      DBMS_OUTPUT.PUT_LINE(RPAD(r.rating_id, 9) || RPAD(r.viewer_id, 8) || RPAD(SUBSTR(r.title, 1, 40), 42)
                           || LPAD(r.rating, 6) || LPAD(TO_CHAR(r.avg_rating, 'FM0.00'), 9));
    END LOOP;
    IF n = 0 THEN
      DBMS_OUTPUT.PUT_LINE('Nothing is waiting for review.');
    END IF;
  END list_pending;

  PROCEDURE approve_rating (p_user_id IN NUMBER, p_rating_id IN NUMBER, p_note IN VARCHAR2,
                            p_message OUT VARCHAR2) IS
  BEGIN
    decide(p_user_id, p_rating_id, 'APPROVED', p_note, p_message);
  END approve_rating;

  PROCEDURE reject_rating (p_user_id IN NUMBER, p_rating_id IN NUMBER, p_note IN VARCHAR2,
                           p_message OUT VARCHAR2) IS
  BEGIN
    decide(p_user_id, p_rating_id, 'REJECTED', p_note, p_message);
  END reject_rating;
END pkg_moderator;
/

-- ===========================================================
-- PACKAGE pkg_admin
-- ===========================================================
CREATE OR REPLACE PACKAGE pkg_admin AS
  PROCEDURE create_user (p_admin_id IN NUMBER, p_username IN VARCHAR2, p_role IN VARCHAR2,
                         p_viewer_id IN NUMBER, p_new_id OUT NUMBER);
  PROCEDURE set_user_status (p_admin_id IN NUMBER, p_target_id IN NUMBER, p_status IN VARCHAR2,
                             p_message OUT VARCHAR2);
  PROCEDURE change_role (p_admin_id IN NUMBER, p_target_id IN NUMBER, p_role IN VARCHAR2);
  PROCEDURE link_viewer (p_admin_id IN NUMBER, p_target_id IN NUMBER, p_viewer_id IN NUMBER);
  PROCEDURE audit_report (p_admin_id IN NUMBER, p_n IN NUMBER DEFAULT 10);
END pkg_admin;
/

CREATE OR REPLACE PACKAGE BODY pkg_admin AS

  PROCEDURE check_role_exists (p_role IN VARCHAR2) IS
    v_cnt NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM app_roles WHERE role_code = p_role;
    IF v_cnt = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action,
        'Role ' || NVL(p_role, 'NULL') || ' does not exist.');
    END IF;
  END check_role_exists;

  PROCEDURE check_viewer_exists (p_viewer_id IN NUMBER) IS
    v_cnt NUMBER;
  BEGIN
    IF p_viewer_id IS NOT NULL THEN
      SELECT COUNT(*) INTO v_cnt FROM viewers WHERE viewer_id = p_viewer_id;
      IF v_cnt = 0 THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action,
          'Viewer profile ' || p_viewer_id || ' does not exist.');
      END IF;
    END IF;
  END check_viewer_exists;

  PROCEDURE check_target_exists (p_target_id IN NUMBER) IS
    v_cnt NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM app_users WHERE app_user_id = p_target_id;
    IF v_cnt = 0 THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action,
        'User ' || NVL(TO_CHAR(p_target_id), 'NULL') || ' does not exist.');
    END IF;
  END check_target_exists;

  PROCEDURE create_user (p_admin_id IN NUMBER, p_username IN VARCHAR2, p_role IN VARCHAR2,
                         p_viewer_id IN NUMBER, p_new_id OUT NUMBER)
  IS
  BEGIN
    pkg_security.check_access(p_admin_id, 'MANAGE_USERS');
    IF TRIM(p_username) IS NULL THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action, 'A user needs a username.');
    END IF;
    check_role_exists(p_role);
    check_viewer_exists(p_viewer_id);
    BEGIN
      INSERT INTO app_users (username, role_code, viewer_id)
      VALUES (TRIM(p_username), p_role, p_viewer_id)
      RETURNING app_user_id INTO p_new_id;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action,
          'Username ' || TRIM(p_username) || ' (or that viewer profile) is already used by another account.');
    END;
  END create_user;

  PROCEDURE set_user_status (p_admin_id IN NUMBER, p_target_id IN NUMBER, p_status IN VARCHAR2,
                             p_message OUT VARCHAR2)
  IS
    v_name app_users.username%TYPE;
  BEGIN
    pkg_security.check_access(p_admin_id, 'MANAGE_USERS');
    IF p_status NOT IN ('ACTIVE', 'INACTIVE') THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action, 'Status must be ACTIVE or INACTIVE.');
    END IF;
    IF p_admin_id = p_target_id AND p_status = 'INACTIVE' THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action, 'You cannot deactivate your own account.');
    END IF;
    check_target_exists(p_target_id);
    UPDATE app_users SET status = p_status WHERE app_user_id = p_target_id
    RETURNING username INTO v_name;
    p_message := 'User ' || v_name || ' is now ' || p_status || '.';
  END set_user_status;

  PROCEDURE change_role (p_admin_id IN NUMBER, p_target_id IN NUMBER, p_role IN VARCHAR2) IS
  BEGIN
    pkg_security.check_access(p_admin_id, 'MANAGE_USERS');
    check_role_exists(p_role);
    check_target_exists(p_target_id);
    UPDATE app_users SET role_code = p_role WHERE app_user_id = p_target_id;
  END change_role;

  PROCEDURE link_viewer (p_admin_id IN NUMBER, p_target_id IN NUMBER, p_viewer_id IN NUMBER) IS
  BEGIN
    pkg_security.check_access(p_admin_id, 'MANAGE_USERS');
    check_target_exists(p_target_id);
    check_viewer_exists(p_viewer_id);
    BEGIN
      UPDATE app_users SET viewer_id = p_viewer_id WHERE app_user_id = p_target_id;
    EXCEPTION
      WHEN DUP_VAL_ON_INDEX THEN
        RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action,
          'Viewer profile ' || p_viewer_id || ' is already linked to another account.');
    END;
  END link_viewer;

  PROCEDURE audit_report (p_admin_id IN NUMBER, p_n IN NUMBER DEFAULT 10) IS
    CURSOR c_log (cp_n IN NUMBER) IS
      SELECT changed_at, app_user, action, table_name, record_id, new_value
        FROM audit_log ORDER BY audit_id DESC FETCH FIRST cp_n ROWS ONLY;
  BEGIN
    pkg_security.check_access(p_admin_id, 'VIEW_AUDIT');
    DBMS_OUTPUT.PUT_LINE('AUDIT LOG - last ' || p_n || ' entries (newest first)');
    DBMS_OUTPUT.PUT_LINE(RPAD('When', 17) || RPAD('Who', 15) || RPAD('Action', 9) || RPAD('Table', 13)
                         || RPAD('Record', 9) || 'New value');
    FOR r IN c_log(p_n) LOOP
      DBMS_OUTPUT.PUT_LINE(RPAD(TO_CHAR(r.changed_at, 'DD-MON HH24:MI:SS'), 17)
                           || RPAD(NVL(r.app_user, '-'), 15) || RPAD(r.action, 9)
                           || RPAD(r.table_name, 13) || RPAD(NVL(r.record_id, '-'), 9)
                           || SUBSTR(r.new_value, 1, 60));
    END LOOP;
  END audit_report;
END pkg_admin;
/

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors ORDER BY name, type, sequence;

PROMPT === Package status (expect VALID) ===
SELECT object_name, object_type, status FROM user_objects
 WHERE object_name IN ('PKG_PREDICTIONS','PKG_VIEWER','PKG_CURATOR','PKG_MODERATOR','PKG_ADMIN')
 ORDER BY object_name, object_type;

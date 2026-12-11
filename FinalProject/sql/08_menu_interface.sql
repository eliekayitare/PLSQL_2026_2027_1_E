-- =====================================================================
-- Script  : 08_menu_interface.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (after 05)
-- Purpose : Interface Option B - one procedure per user action, run in
--           SQL Developer, with formatted DBMS_OUTPUT. The menu has NO
--           business logic: it finds the user id, calls the role package,
--           and prints OK or the ORA-20xxx error message.
-- Use     : SET SERVEROUTPUT ON SIZE UNLIMITED
--           EXEC pkg_cinerate_menu.help;
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

CREATE OR REPLACE PACKAGE pkg_cinerate_menu AS
  PROCEDURE help;
  -- viewer / moderator
  PROCEDURE m_rate      (p_username IN VARCHAR2, p_movie_id IN NUMBER, p_rating IN NUMBER);
  PROCEDURE m_edit      (p_username IN VARCHAR2, p_movie_id IN NUMBER, p_new_rating IN NUMBER);
  PROCEDURE m_watchlist (p_username IN VARCHAR2, p_movie_id IN NUMBER);
  PROCEDURE m_top       (p_username IN VARCHAR2, p_n IN NUMBER DEFAULT 10, p_genre IN VARCHAR2 DEFAULT NULL);
  PROCEDURE m_recommend (p_username IN VARCHAR2, p_n IN NUMBER DEFAULT 5);
  -- curator
  PROCEDURE m_add_movie (p_username IN VARCHAR2, p_title IN VARCHAR2, p_release_date IN DATE, p_genre_ids IN VARCHAR2);
  PROCEDURE m_archive   (p_username IN VARCHAR2, p_movie_id IN NUMBER);
  -- moderator
  PROCEDURE m_pending   (p_username IN VARCHAR2);
  PROCEDURE m_decide    (p_username IN VARCHAR2, p_rating_id IN NUMBER, p_decision IN VARCHAR2,
                         p_note IN VARCHAR2 DEFAULT NULL);   -- 'APPROVE' or 'REJECT'
  -- admin
  PROCEDURE m_set_status (p_username IN VARCHAR2, p_target_username IN VARCHAR2, p_status IN VARCHAR2);
  PROCEDURE m_load       (p_username IN VARCHAR2);
  PROCEDURE m_audit      (p_username IN VARCHAR2, p_n IN NUMBER DEFAULT 10);
END pkg_cinerate_menu;
/

CREATE OR REPLACE PACKAGE BODY pkg_cinerate_menu AS

  FUNCTION get_uid (p_username IN VARCHAR2) RETURN NUMBER IS
    v_id app_users.app_user_id%TYPE;
  BEGIN
    SELECT app_user_id INTO v_id FROM app_users WHERE username = p_username;
    RETURN v_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(pkg_errors.c_unknown_user, 'Unknown username ' || p_username || '.');
  END uid;

  PROCEDURE banner (p_user IN VARCHAR2, p_action IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('>> ' || p_user || ' : ' || p_action);
  END banner;

  PROCEDURE ok (p_msg IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('   OK    ' || p_msg);
  END ok;

  PROCEDURE fail IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('   ERROR ' || SQLERRM);
  END fail;

  PROCEDURE help IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('CINERATE MENU  (EXEC pkg_cinerate_menu.<action>(...))');
    DBMS_OUTPUT.PUT_LINE('  VIEWER    m_rate(user, movie_id, rating)      m_edit(user, movie_id, new_rating)');
    DBMS_OUTPUT.PUT_LINE('            m_watchlist(user, movie_id)         m_top(user, n, genre)');
    DBMS_OUTPUT.PUT_LINE('            m_recommend(user, n)');
    DBMS_OUTPUT.PUT_LINE('  CURATOR   m_add_movie(user, title, date, genre_ids)   m_archive(user, movie_id)');
    DBMS_OUTPUT.PUT_LINE('  MODERATOR m_pending(user)                     m_decide(user, rating_id, ''APPROVE''|''REJECT'', note)');
    DBMS_OUTPUT.PUT_LINE('  ADMIN     m_set_status(user, target_user, ''ACTIVE''|''INACTIVE'')');
    DBMS_OUTPUT.PUT_LINE('            m_load(user)                        m_audit(user, n)');
  END help;

  PROCEDURE m_rate (p_username IN VARCHAR2, p_movie_id IN NUMBER, p_rating IN NUMBER) IS
    v_msg VARCHAR2(400);
  BEGIN
    banner(p_username, 'rate movie ' || p_movie_id || ' with ' || p_rating);
    pkg_viewer.rate_movie(get_uid(p_username), p_movie_id, p_rating, v_msg);
    ok(v_msg);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_rate;

  PROCEDURE m_edit (p_username IN VARCHAR2, p_movie_id IN NUMBER, p_new_rating IN NUMBER) IS
    v_msg VARCHAR2(400);
  BEGIN
    banner(p_username, 'change rating of movie ' || p_movie_id || ' to ' || p_new_rating);
    pkg_viewer.edit_rating(get_uid(p_username), p_movie_id, p_new_rating, v_msg);
    ok(v_msg);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_edit;

  PROCEDURE m_watchlist (p_username IN VARCHAR2, p_movie_id IN NUMBER) IS
    v_msg VARCHAR2(400);
  BEGIN
    banner(p_username, 'add movie ' || p_movie_id || ' to watchlist');
    pkg_viewer.add_to_watchlist(get_uid(p_username), p_movie_id, v_msg);
    ok(v_msg);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_watchlist;

  PROCEDURE m_top (p_username IN VARCHAR2, p_n IN NUMBER DEFAULT 10, p_genre IN VARCHAR2 DEFAULT NULL) IS
  BEGIN
    banner(p_username, 'top movies');
    pkg_viewer.top_movies(get_uid(p_username), p_n, p_genre);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_top;

  PROCEDURE m_recommend (p_username IN VARCHAR2, p_n IN NUMBER DEFAULT 5) IS
  BEGIN
    banner(p_username, 'recommendations');
    pkg_viewer.show_recommendations(get_uid(p_username), p_n);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_recommend;

  PROCEDURE m_add_movie (p_username IN VARCHAR2, p_title IN VARCHAR2, p_release_date IN DATE,
                         p_genre_ids IN VARCHAR2) IS
    v_msg VARCHAR2(400);
    v_id  NUMBER;
  BEGIN
    banner(p_username, 'add movie "' || p_title || '"');
    pkg_curator.add_movie(get_uid(p_username), p_title, p_release_date, p_genre_ids, v_id, v_msg);
    ok(v_msg);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_add_movie;

  PROCEDURE m_archive (p_username IN VARCHAR2, p_movie_id IN NUMBER) IS
    v_msg VARCHAR2(400);
  BEGIN
    banner(p_username, 'archive movie ' || p_movie_id);
    pkg_curator.archive_movie(get_uid(p_username), p_movie_id, v_msg);
    ok(v_msg);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_archive;

  PROCEDURE m_pending (p_username IN VARCHAR2) IS
  BEGIN
    banner(p_username, 'ratings waiting for review');
    pkg_moderator.list_pending(get_uid(p_username));
  EXCEPTION WHEN OTHERS THEN fail;
  END m_pending;

  PROCEDURE m_decide (p_username IN VARCHAR2, p_rating_id IN NUMBER, p_decision IN VARCHAR2,
                      p_note IN VARCHAR2 DEFAULT NULL) IS
    v_msg VARCHAR2(400);
  BEGIN
    banner(p_username, UPPER(p_decision) || ' rating ' || p_rating_id);
    IF UPPER(p_decision) = 'APPROVE' THEN
      pkg_moderator.approve_rating(get_uid(p_username), p_rating_id, p_note, v_msg);
    ELSIF UPPER(p_decision) = 'REJECT' THEN
      pkg_moderator.reject_rating(get_uid(p_username), p_rating_id, p_note, v_msg);
    ELSE
      RAISE_APPLICATION_ERROR(pkg_errors.c_bad_admin_action, 'Decision must be APPROVE or REJECT.');
    END IF;
    ok(v_msg);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_decide;

  PROCEDURE m_set_status (p_username IN VARCHAR2, p_target_username IN VARCHAR2, p_status IN VARCHAR2) IS
    v_msg VARCHAR2(400);
  BEGIN
    banner(p_username, 'set ' || p_target_username || ' to ' || p_status);
    pkg_admin.set_user_status(get_uid(p_username), get_uid(p_target_username), p_status, v_msg);
    ok(v_msg);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_set_status;

  PROCEDURE m_load (p_username IN VARCHAR2) IS
  BEGIN
    banner(p_username, 'run the data load');
    pkg_load.run_load(get_uid(p_username));
  EXCEPTION WHEN OTHERS THEN fail;
  END m_load;

  PROCEDURE m_audit (p_username IN VARCHAR2, p_n IN NUMBER DEFAULT 10) IS
  BEGIN
    banner(p_username, 'audit log');
    pkg_admin.audit_report(get_uid(p_username), p_n);
  EXCEPTION WHEN OTHERS THEN fail;
  END m_audit;
END pkg_cinerate_menu;
/

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors ORDER BY name, type, sequence;

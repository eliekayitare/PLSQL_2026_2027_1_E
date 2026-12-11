-- =====================================================================
-- Script  : 10_demo.sql   (final demo, 14 steps, same order as the example video)
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1, SQL Developer, SELECT one STEP at a time and press F5.
-- Before  : scripts 00-08 done. Run the load (step 5), then 09_seed_demo_users.sql,
--           then run the Python notebooks 02 (prediction) once, so steps 11 and 12 have data.
-- The demo changes data (ratings, movies, accounts). To start again from zero:
--           99_reset.sql, then 00-09.
-- =====================================================================
SET DEFINE ON
SET VERIFY OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- =====================================================================
-- STEP 1  Introduce the problem in 30 seconds (say it, do not run it)
--   Problem : people choose films with too little information; new or controversial
--             ratings can distort the average, and nobody checks them.
--   Users   : Viewer (rate, watchlist, recommendations), Curator (catalogue),
--             Moderator (reviews suspicious ratings), Admin (accounts, load, audit).
--   Data    : MovieLens 100K (GroupLens): 100,000 ratings, 943 viewers, 1,682 movies.
--   Rules   : R1-R8 (see README). Questions: Q1-Q6.
-- STEP 2  Branch and Git history (terminal)
--   git branch
--   git log --oneline --date=short --format='%ad %s' | head -12
-- STEP 3  Database design: show the ER diagram (README / SQL Developer Data Modeler)
-- =====================================================================

-- =====================================================================
-- STEP 4  Prove the tables and constraints exist
-- =====================================================================
SELECT table_name,
       COUNT(CASE WHEN constraint_type = 'P' THEN 1 END) AS pk,
       COUNT(CASE WHEN constraint_type = 'R' THEN 1 END) AS fk,
       COUNT(CASE WHEN constraint_type = 'C' AND constraint_name NOT LIKE 'SYS\_%' ESCAPE '\' THEN 1 END) AS chk
  FROM user_constraints
 WHERE table_name IN (SELECT table_name FROM user_tables WHERE table_name NOT LIKE 'EXT\_%' ESCAPE '\')
 GROUP BY table_name ORDER BY table_name;

SELECT object_type, status, COUNT(*) AS objects
  FROM user_objects WHERE object_type IN ('PACKAGE','PACKAGE BODY','TRIGGER','VIEW')
 GROUP BY object_type, status ORDER BY object_type;

-- =====================================================================
-- STEP 5  Load the real data and show the load report  (admin_alice = user 1)
-- =====================================================================
EXEC pkg_load.run_load(p_user_id => 1);

-- a few rejected rows with their reason
SELECT source_name, reason, raw_row
  FROM load_rejects
 WHERE load_run_id = (SELECT MAX(load_run_id) FROM load_runs)
 FETCH FIRST 5 ROWS ONLY;

-- counts must match the files: 100000 ratings, 943 viewers, 1682 movies (minus rejects)
SELECT (SELECT COUNT(*) FROM ratings) AS ratings, (SELECT COUNT(*) FROM viewers) AS viewers,
       (SELECT COUNT(*) FROM movies)  AS movies,  (SELECT COUNT(*) FROM movie_genres) AS movie_genres
  FROM dual;

-- Dirty rows on purpose: five bad ratings and one bad movie go to staging,
-- and the same load procedure (without re-reading the files) must reject them.
INSERT INTO stg_ratings (user_id, item_id, rating, ts) VALUES ('1',    '50', '9', '880000000');   -- RATING_OUT_OF_RANGE
INSERT INTO stg_ratings (user_id, item_id, rating, ts) VALUES ('1',    '50', '4', '100');         -- BAD_TIMESTAMP
INSERT INTO stg_ratings (user_id, item_id, rating, ts) VALUES ('1',    NULL, '4', '880000000');   -- MISSING_VALUE
INSERT INTO stg_ratings (user_id, item_id, rating, ts) VALUES ('99999','50', '4', '880000000');   -- ORPHAN_REFERENCE (no such viewer)
INSERT INTO stg_ratings (user_id, item_id, rating, ts)
  SELECT TO_CHAR(viewer_id), TO_CHAR(movie_id), '4', '880000000' FROM ratings FETCH FIRST 1 ROW ONLY;  -- DUPLICATE_RATING
INSERT INTO stg_movies (item_id, title, release_date) VALUES ('9001', 'unknown', '01-Jan-1999');  -- MISSING_TITLE
COMMIT;
EXEC pkg_load.run_load(p_user_id => 1, p_restage => FALSE);

-- >>> now run 09_seed_demo_users.sql (demo accounts), then continue <<<

-- =====================================================================
-- STEP 6  Break each business rule once, then run it correctly
--   The menu prints the ORA-20xxx message written by the package.
-- =====================================================================
-- pick a popular, well-rated movie that viewer_jean has not rated (average 3.5 or more)
COLUMN v_mid  NEW_VALUE v_mid  NOPRINT
COLUMN v_mid2 NEW_VALUE v_mid2 NOPRINT
SELECT MIN(m.movie_id) AS v_mid FROM movies m
 WHERE m.status = 'ACTIVE' AND m.rating_count >= 20 AND m.avg_rating >= 3.5
   AND NOT EXISTS (SELECT 1 FROM ratings r JOIN app_users u ON u.viewer_id = r.viewer_id
                    WHERE u.username = 'viewer_jean' AND r.movie_id = m.movie_id);
SELECT MIN(m.movie_id) AS v_mid2 FROM movies m
 WHERE m.status = 'ACTIVE' AND m.rating_count >= 20 AND m.avg_rating >= 3.5 AND m.movie_id > &v_mid
   AND NOT EXISTS (SELECT 1 FROM ratings r JOIN app_users u ON u.viewer_id = r.viewer_id
                    WHERE u.username = 'viewer_jean' AND r.movie_id = m.movie_id);

SELECT movie_id, title, rating_count, avg_rating FROM movies WHERE movie_id IN (&v_mid, &v_mid2);

EXEC pkg_cinerate_menu.help;
-- R1 : rating 9 and rating 3.5 are refused
EXEC pkg_cinerate_menu.m_rate('viewer_jean', &v_mid, 9);
EXEC pkg_cinerate_menu.m_rate('viewer_jean', &v_mid, 3.5);
-- movie that does not exist
EXEC pkg_cinerate_menu.m_rate('viewer_jean', 99999, 4);
-- correct: rating 4 is close to the average -> APPROVED
EXEC pkg_cinerate_menu.m_rate('viewer_jean', &v_mid2, 4);
-- R2 : the same movie again is refused
EXEC pkg_cinerate_menu.m_rate('viewer_jean', &v_mid2, 5);
-- R5 : rating 1 on a movie with average 3.5+ is far from the average -> PENDING_REVIEW
EXEC pkg_cinerate_menu.m_rate('viewer_jean', &v_mid, 1);

-- R2 : three edits are allowed, the fourth is refused
EXEC pkg_cinerate_menu.m_edit('viewer_jean', &v_mid2, 3);
EXEC pkg_cinerate_menu.m_edit('viewer_jean', &v_mid2, 2);
EXEC pkg_cinerate_menu.m_edit('viewer_jean', &v_mid2, 4);
EXEC pkg_cinerate_menu.m_edit('viewer_jean', &v_mid2, 5);

-- R4 : unreleased and archived movies (the curator creates two demo movies; genre 1 = Action)
EXEC pkg_cinerate_menu.m_add_movie('curator_chris', 'Demo Future Film', ADD_MONTHS(TRUNC(SYSDATE), 6), '1');
EXEC pkg_cinerate_menu.m_add_movie('curator_chris', 'Demo Classic Film', DATE '2000-01-01', '1,5');
EXEC pkg_cinerate_menu.m_add_movie('curator_chris', '', DATE '2000-01-01', '1');            -- R8: no title
EXEC pkg_cinerate_menu.m_add_movie('curator_chris', 'Bad genre', DATE '2000-01-01', '999'); -- R8: unknown genre
COLUMN v_future  NEW_VALUE v_future  NOPRINT
COLUMN v_classic NEW_VALUE v_classic NOPRINT
SELECT MAX(CASE WHEN title = 'Demo Future Film'  THEN movie_id END) AS v_future,
       MAX(CASE WHEN title = 'Demo Classic Film' THEN movie_id END) AS v_classic FROM movies;
EXEC pkg_cinerate_menu.m_rate('viewer_grace', &v_future, 4);        -- R4 not released
EXEC pkg_cinerate_menu.m_archive('curator_chris', &v_classic);
EXEC pkg_cinerate_menu.m_archive('curator_chris', &v_classic);      -- already archived
EXEC pkg_cinerate_menu.m_rate('viewer_grace', &v_classic, 4);       -- R4 archived (package)
-- even a direct INSERT is stopped by trigger TRG_RATING_BLOCK_INVALID (R4)
INSERT INTO ratings (viewer_id, movie_id, rating) VALUES (2, &v_classic, 4);

-- =====================================================================
-- STEP 7  Roles and inactive accounts are stopped (R3)
-- =====================================================================
EXEC pkg_cinerate_menu.m_rate('viewer_inactive', &v_mid, 4);         -- ORA-20001 inactive
EXEC pkg_cinerate_menu.m_archive('viewer_jean', &v_mid);             -- ORA-20002 a VIEWER cannot archive
EXEC pkg_cinerate_menu.m_load('curator_chris');                      -- ORA-20002 a CURATOR cannot load
EXEC pkg_cinerate_menu.m_set_status('admin_alice', 'admin_alice', 'INACTIVE');  -- an admin cannot lock out himself or herself
-- the refusals are in the history too (action DENIED)
SELECT changed_at, app_user, action, new_value FROM audit_log WHERE action = 'DENIED' ORDER BY audit_id DESC FETCH FIRST 3 ROWS ONLY;

-- =====================================================================
-- STEP 8  The triggers fire (automatic actions) and the history records them
-- =====================================================================
SELECT trigger_name, triggering_event, table_name, status FROM user_triggers ORDER BY table_name, trigger_name;

-- trigger 2 + 4 : the rating of step 6 was held (status calculated, alert created)
SELECT r.rating_id, r.rating, r.status, r.edit_count FROM ratings r JOIN app_users u ON u.viewer_id = r.viewer_id
 WHERE u.username = 'viewer_jean' AND r.movie_id = &v_mid;
SELECT alert_id, alert_type, movie_id, message, status FROM alerts ORDER BY alert_id DESC FETCH FIRST 3 ROWS ONLY;

-- trigger 3 : the held rating does NOT count; the average changes only after approval
SELECT movie_id, title, rating_count, avg_rating FROM movies WHERE movie_id = &v_mid;
EXEC pkg_cinerate_menu.m_pending('mod_maya');

-- R7 : a moderator cannot decide on his or her own rating
EXEC pkg_cinerate_menu.m_rate('mod_maya', &v_mid, 1);
COLUMN v_own  NEW_VALUE v_own  NOPRINT
COLUMN v_jean NEW_VALUE v_jean NOPRINT
SELECT MAX(CASE WHEN u.username = 'mod_maya'    THEN r.rating_id END) AS v_own,
       MAX(CASE WHEN u.username = 'viewer_jean' THEN r.rating_id END) AS v_jean
  FROM ratings r JOIN app_users u ON u.viewer_id = r.viewer_id WHERE r.movie_id = &v_mid;
EXEC pkg_cinerate_menu.m_decide('mod_maya', &v_own, 'APPROVE', 'my own rating');            -- ORA-20022
EXEC pkg_cinerate_menu.m_decide('viewer_jean', &v_jean, 'APPROVE', 'not a moderator');      -- ORA-20002
EXEC pkg_cinerate_menu.m_decide('mod_maya', &v_jean, 'APPROVE', 'checked, honest opinion'); -- OK
EXEC pkg_cinerate_menu.m_decide('mod_maya', &v_jean, 'APPROVE', 'again');                   -- ORA-20021 not pending
SELECT movie_id, title, rating_count, avg_rating FROM movies WHERE movie_id = &v_mid;       -- count +1 after approval

-- trigger 9 : the audit log is immutable
UPDATE audit_log SET app_user = 'someone else' WHERE ROWNUM = 1;
DELETE FROM audit_log WHERE ROWNUM = 1;

-- =====================================================================
-- STEP 9  The history: who, what, when (application user, not only the database user)
-- =====================================================================
EXEC pkg_cinerate_menu.m_audit('admin_alice', 14);
SELECT changed_at, app_user, action, table_name, record_id, new_value
  FROM audit_log ORDER BY audit_id DESC FETCH FIRST 6 ROWS ONLY;

-- =====================================================================
-- STEP 10  Answers, charts and 3 findings: open notebooks/01_eda_findings.ipynb
--          Each chart answers one question (Q1-Q6) and names the v_ai_* view it comes from.
-- =====================================================================

-- =====================================================================
-- STEP 11  Prediction: two methods on the same test period, and how the system uses it
--          (needs notebooks/02_prediction.ipynb to have run)
-- =====================================================================
SELECT method, n_test, rmse, mae, chosen, split_note FROM prediction_eval ORDER BY rmse;
EXEC pkg_cinerate_menu.m_recommend('viewer_jean', 5);
-- trigger 5 : rate a recommended movie far below its prediction -> PREDICTION_GAP alert
COLUMN v_rec NEW_VALUE v_rec NOPRINT
SELECT movie_id AS v_rec FROM (
  SELECT p.movie_id FROM predictions p JOIN prediction_eval e ON e.method = p.method AND e.chosen = 'Y'
   WHERE p.viewer_id = 1 AND p.predicted_rating >= 3.5
     AND NOT EXISTS (SELECT 1 FROM ratings r WHERE r.viewer_id = 1 AND r.movie_id = p.movie_id)
   ORDER BY p.predicted_rating DESC) WHERE ROWNUM = 1;
EXEC pkg_cinerate_menu.m_rate('viewer_jean', &v_rec, 1);
SELECT alert_type, message, status FROM alerts WHERE alert_type = 'PREDICTION_GAP' ORDER BY alert_id DESC FETCH FIRST 2 ROWS ONLY;

-- =====================================================================
-- STEP 12  Ask your system: notebooks/03_ask_cinerate.ipynb
--          Ask one question the data can answer and one it cannot.
--          Show that the connection is AI_READER and what it may read:
-- =====================================================================
SELECT table_name, privilege FROM user_tab_privs_made WHERE grantee = 'AI_READER' ORDER BY table_name;

-- =====================================================================
-- STEP 13  Easy way to use the system (Option B: the menu above)
--          One procedure per user action, errors printed as ORA-20xxx messages.
-- =====================================================================
EXEC pkg_cinerate_menu.m_top('viewer_jean', 5);
EXEC pkg_cinerate_menu.m_top('viewer_jean', 5, 'Comedy');

-- =====================================================================
-- STEP 14  Live change: "Change rule R5 from 2 stars to 1 star."
--          The rule lives in ONE place: the constant in the package pkg_rules.
--          Explain every line. If you see ORA-04068 after the recompile, run the line again.
-- =====================================================================
-- before: a rating 2 stars (or more) from the average is held. A rating 1.5 away is accepted.
CREATE OR REPLACE PACKAGE pkg_rules AS
  c_min_rating        CONSTANT NUMBER := 1;
  c_max_rating        CONSTANT NUMBER := 5;
  c_max_edits         CONSTANT NUMBER := 3;
  c_deviation_stars   CONSTANT NUMBER := 1;     -- was 2 (rule R5)
  c_min_ratings_check CONSTANT NUMBER := 20;
  c_min_ratings_rank  CONSTANT NUMBER := 10;
  c_gap_alert_stars   CONSTANT NUMBER := 2;
  FUNCTION fn_classify_rating (p_movie_id IN NUMBER, p_rating IN NUMBER) RETURN VARCHAR2;
  FUNCTION fn_rank_eligible (p_movie_id IN NUMBER) RETURN VARCHAR2;
END pkg_rules;
/
SELECT object_name, object_type, status FROM user_objects WHERE object_name = 'PKG_RULES';
-- test with a movie whose average is 3.5 or more: rating 2 is now 1.5 or more away -> PENDING_REVIEW
SELECT pkg_rules.fn_classify_rating(&v_mid2, 2) AS status_for_rating_2 FROM dual;

-- put the rule back to 2 stars (same text, c_deviation_stars := 2)
CREATE OR REPLACE PACKAGE pkg_rules AS
  c_min_rating        CONSTANT NUMBER := 1;
  c_max_rating        CONSTANT NUMBER := 5;
  c_max_edits         CONSTANT NUMBER := 3;
  c_deviation_stars   CONSTANT NUMBER := 2;     -- rule R5
  c_min_ratings_check CONSTANT NUMBER := 20;
  c_min_ratings_rank  CONSTANT NUMBER := 10;
  c_gap_alert_stars   CONSTANT NUMBER := 2;
  FUNCTION fn_classify_rating (p_movie_id IN NUMBER, p_rating IN NUMBER) RETURN VARCHAR2;
  FUNCTION fn_rank_eligible (p_movie_id IN NUMBER) RETURN VARCHAR2;
END pkg_rules;
/
SELECT pkg_rules.fn_classify_rating(&v_mid2, 2) AS status_for_rating_2 FROM dual;

-- final health check: nothing invalid, no compilation error
SELECT object_name, object_type, status FROM user_objects WHERE status <> 'VALID';
SELECT name, type, line, text FROM user_errors;

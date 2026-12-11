-- =====================================================================
-- Script  : 07_views_ai.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (after 05; load the data before using the views)
-- Purpose : read-only views for the charts and for "Ask your system".
--           The AI user (AI_READER) can SELECT ONLY these v_ai_* views:
--           no table, no account names, no zip codes. Demographic views
--           hide groups with fewer than 20 ratings.
-- =====================================================================
SET DEFINE OFF

-- Q1  Which movies are best rated?
CREATE OR REPLACE VIEW v_ai_movie_stats AS
SELECT m.movie_id,
       m.title,
       EXTRACT(YEAR FROM m.release_date)                                  AS release_year,
       (SELECT LISTAGG(g.genre_name, ', ') WITHIN GROUP (ORDER BY g.genre_name)
          FROM movie_genres mg JOIN genres g ON g.genre_id = mg.genre_id
         WHERE mg.movie_id = m.movie_id)                                  AS genres,
       m.rating_count,
       m.avg_rating,
       CASE WHEN m.rating_count >= 10 THEN 'Y' ELSE 'N' END               AS rank_eligible,
       m.status
  FROM movies m;

-- Q2  Which genres do viewers like most, and watch most?
CREATE OR REPLACE VIEW v_ai_genre_stats AS
SELECT g.genre_name,
       COUNT(DISTINCT mg.movie_id)         AS movies,
       COUNT(r.rating_id)                  AS ratings,
       ROUND(AVG(r.rating), 2)             AS avg_rating
  FROM genres g
  JOIN movie_genres mg ON mg.genre_id = g.genre_id
  LEFT JOIN ratings r  ON r.movie_id = mg.movie_id AND r.status = 'APPROVED'
 GROUP BY g.genre_name;

-- Q3  Do ratings differ by gender and age group? (groups under 20 ratings are hidden)
CREATE OR REPLACE VIEW v_ai_demographics AS
SELECT v.gender,
       CASE WHEN v.age < 18 THEN 'Under 18' WHEN v.age < 25 THEN '18-24'
            WHEN v.age < 35 THEN '25-34'    WHEN v.age < 45 THEN '35-44'
            WHEN v.age < 55 THEN '45-54'    WHEN v.age < 65 THEN '55-64'
            ELSE '65+' END                  AS age_band,
       o.occupation_name,
       COUNT(*)                             AS ratings,
       ROUND(AVG(r.rating), 2)              AS avg_rating
  FROM ratings r
  JOIN viewers v     ON v.viewer_id = r.viewer_id
  JOIN occupations o ON o.occupation_id = v.occupation_id
 WHERE r.status = 'APPROVED'
 GROUP BY v.gender,
          CASE WHEN v.age < 18 THEN 'Under 18' WHEN v.age < 25 THEN '18-24'
               WHEN v.age < 35 THEN '25-34'    WHEN v.age < 45 THEN '35-44'
               WHEN v.age < 55 THEN '45-54'    WHEN v.age < 65 THEN '55-64'
               ELSE '65+' END,
          o.occupation_name
HAVING COUNT(*) >= 20;

-- Q3 (genre side)  genre x gender x age group (groups under 20 ratings are hidden)
CREATE OR REPLACE VIEW v_ai_genre_demographics AS
SELECT g.genre_name,
       v.gender,
       CASE WHEN v.age < 25 THEN 'Under 25' WHEN v.age < 45 THEN '25-44' ELSE '45+' END AS age_group,
       COUNT(*)                AS ratings,
       ROUND(AVG(r.rating), 2) AS avg_rating
  FROM ratings r
  JOIN viewers v       ON v.viewer_id = r.viewer_id
  JOIN movie_genres mg ON mg.movie_id = r.movie_id
  JOIN genres g        ON g.genre_id  = mg.genre_id
 WHERE r.status = 'APPROVED'
 GROUP BY g.genre_name, v.gender,
          CASE WHEN v.age < 25 THEN 'Under 25' WHEN v.age < 45 THEN '25-44' ELSE '45+' END
HAVING COUNT(*) >= 20;

-- Q4  How does rating activity change over time?
CREATE OR REPLACE VIEW v_ai_weekly_activity AS
SELECT TRUNC(r.rated_at, 'IW')        AS week_start,
       COUNT(*)                       AS ratings,
       COUNT(DISTINCT r.viewer_id)    AS active_viewers,
       ROUND(AVG(r.rating), 2)        AS avg_rating
  FROM ratings r
 WHERE r.status = 'APPROVED'
 GROUP BY TRUNC(r.rated_at, 'IW');

CREATE OR REPLACE VIEW v_ai_rating_distribution AS
SELECT r.rating, COUNT(*) AS ratings
  FROM ratings r WHERE r.status = 'APPROVED'
 GROUP BY r.rating;

-- Q5  What should a viewer watch next?  (viewer_id is only a number: no name, no age)
CREATE OR REPLACE VIEW v_ai_recommendations AS
SELECT p.viewer_id,
       m.title,
       p.predicted_rating,
       p.method
  FROM predictions p
  JOIN prediction_eval e ON e.method = p.method AND e.chosen = 'Y'
  JOIN movies m          ON m.movie_id = p.movie_id
 WHERE m.status = 'ACTIVE'
   AND NOT EXISTS (SELECT 1 FROM ratings r
                    WHERE r.viewer_id = p.viewer_id AND r.movie_id = p.movie_id);

-- Q6  How reliable is the prediction, and how much is waiting for review?
CREATE OR REPLACE VIEW v_ai_model_eval AS
SELECT method, n_test, rmse, mae, chosen, split_note FROM prediction_eval;

CREATE OR REPLACE VIEW v_ai_rating_status AS
SELECT status, COUNT(*) AS ratings FROM ratings GROUP BY status;

-- The AI user may read these views and nothing else
GRANT SELECT ON v_ai_movie_stats         TO ai_reader;
GRANT SELECT ON v_ai_genre_stats         TO ai_reader;
GRANT SELECT ON v_ai_demographics        TO ai_reader;
GRANT SELECT ON v_ai_genre_demographics  TO ai_reader;
GRANT SELECT ON v_ai_weekly_activity     TO ai_reader;
GRANT SELECT ON v_ai_rating_distribution TO ai_reader;
GRANT SELECT ON v_ai_recommendations     TO ai_reader;
GRANT SELECT ON v_ai_model_eval          TO ai_reader;
GRANT SELECT ON v_ai_rating_status       TO ai_reader;

PROMPT === Compilation errors (expect: no rows selected) ===
SELECT name, type, line, text FROM user_errors ORDER BY name, type, sequence;

PROMPT === Views and what AI_READER may read ===
SELECT view_name FROM user_views ORDER BY view_name;
SELECT table_name, privilege, grantee FROM user_tab_privs_made WHERE grantee = 'AI_READER' ORDER BY table_name;

/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 09_prediction.sql
  Purpose : Predict next year's youth unemployment rate for every district,
            compare two methods, and use the better one to warn officers
  Run as  : youth_jobs

  History used: NISR Labour Force Surveys 2022, 2023 and 2024
    - 2023 comes from our own cleaned PERSONS table (pkg_stats.save_year_stats)
    - 2022 and 2024 were calculated the same way from the NISR files in the notebook
      (youth 16-30, one row per person, weighted with the survey weight)

  Method 1  MOVING_AVERAGE : average of the last 2 years
  Method 2  LINEAR_TREND   : straight line through the years (REGR_SLOPE / REGR_INTERCEPT)
  Test      predict 2024 using only 2022-2023, compare with the real 2024,
            and measure the error (MAE = average distance from the real value)
*/

SET SERVEROUTPUT ON

CREATE TABLE prediction_eval (
  eval_id      NUMBER GENERATED ALWAYS AS IDENTITY,
  method       VARCHAR2(30) NOT NULL,
  test_year    NUMBER(4) NOT NULL,
  mae          NUMBER(6,2) NOT NULL,
  is_chosen    CHAR(1) DEFAULT 'N' NOT NULL,
  run_at       DATE DEFAULT SYSDATE NOT NULL,
  CONSTRAINT pk_prediction_eval PRIMARY KEY (eval_id),
  CONSTRAINT ck_eval_method CHECK (method IN ('MOVING_AVERAGE', 'LINEAR_TREND')),
  CONSTRAINT ck_eval_chosen CHECK (is_chosen IN ('Y', 'N'))
);

DELETE FROM district_year_stats WHERE survey_year IN (2022, 2024);

INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 34953, 9278, 26.5 FROM districts WHERE district_name = 'Bugesera';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 34507, 7429, 21.5 FROM districts WHERE district_name = 'Burera';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 45969, 8483, 18.5 FROM districts WHERE district_name = 'Gakenke';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 117934, 29371, 24.9 FROM districts WHERE district_name = 'Gasabo';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 58483, 16283, 27.8 FROM districts WHERE district_name = 'Gatsibo';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 46377, 11698, 25.2 FROM districts WHERE district_name = 'Gicumbi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 38849, 9353, 24.1 FROM districts WHERE district_name = 'Gisagara';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 37460, 8981, 24.0 FROM districts WHERE district_name = 'Huye';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 38526, 12131, 31.5 FROM districts WHERE district_name = 'Kamonyi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 38910, 12426, 31.9 FROM districts WHERE district_name = 'Karongi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 43321, 10893, 25.1 FROM districts WHERE district_name = 'Kayonza';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 81945, 20047, 24.5 FROM districts WHERE district_name = 'Kicukiro';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 41689, 8217, 19.7 FROM districts WHERE district_name = 'Kirehe';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 32015, 9215, 28.8 FROM districts WHERE district_name = 'Muhanga';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 61281, 11840, 19.3 FROM districts WHERE district_name = 'Musanze';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 31663, 5956, 18.8 FROM districts WHERE district_name = 'Ngoma';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 30091, 7620, 25.3 FROM districts WHERE district_name = 'Ngororero';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 30844, 9102, 29.5 FROM districts WHERE district_name = 'Nyabihu';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 57231, 16709, 29.2 FROM districts WHERE district_name = 'Nyagatare';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 32640, 9962, 30.5 FROM districts WHERE district_name = 'Nyamagabe';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 22545, 7329, 32.5 FROM districts WHERE district_name = 'Nyamasheke';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 32856, 9103, 27.7 FROM districts WHERE district_name = 'Nyanza';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 57774, 14256, 24.7 FROM districts WHERE district_name = 'Nyarugenge';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 28288, 7300, 25.8 FROM districts WHERE district_name = 'Nyaruguru';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 39686, 9343, 23.5 FROM districts WHERE district_name = 'Rubavu';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 36177, 8076, 22.3 FROM districts WHERE district_name = 'Ruhango';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 33501, 9087, 27.1 FROM districts WHERE district_name = 'Rulindo';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 37122, 10700, 28.8 FROM districts WHERE district_name = 'Rusizi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 33306, 7165, 21.5 FROM districts WHERE district_name = 'Rutsiro';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2022, 42061, 10970, 26.1 FROM districts WHERE district_name = 'Rwamagana';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 62375, 11255, 18.0 FROM districts WHERE district_name = 'Bugesera';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 38063, 6263, 16.5 FROM districts WHERE district_name = 'Burera';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 34273, 6720, 19.6 FROM districts WHERE district_name = 'Gakenke';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 124912, 22955, 18.4 FROM districts WHERE district_name = 'Gasabo';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 48903, 9000, 18.4 FROM districts WHERE district_name = 'Gatsibo';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 42551, 10640, 25.0 FROM districts WHERE district_name = 'Gicumbi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 30550, 6885, 22.5 FROM districts WHERE district_name = 'Gisagara';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 29343, 6247, 21.3 FROM districts WHERE district_name = 'Huye';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 44317, 8948, 20.2 FROM districts WHERE district_name = 'Kamonyi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 32386, 5958, 18.4 FROM districts WHERE district_name = 'Karongi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 45877, 4805, 10.5 FROM districts WHERE district_name = 'Kayonza';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 85926, 15280, 17.8 FROM districts WHERE district_name = 'Kicukiro';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 41886, 8947, 21.4 FROM districts WHERE district_name = 'Kirehe';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 32313, 8114, 25.1 FROM districts WHERE district_name = 'Muhanga';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 50726, 7966, 15.7 FROM districts WHERE district_name = 'Musanze';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 34245, 5127, 15.0 FROM districts WHERE district_name = 'Ngoma';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 26007, 6192, 23.8 FROM districts WHERE district_name = 'Ngororero';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 31419, 4137, 13.2 FROM districts WHERE district_name = 'Nyabihu';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 74444, 11973, 16.1 FROM districts WHERE district_name = 'Nyagatare';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 29170, 4891, 16.8 FROM districts WHERE district_name = 'Nyamagabe';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 32020, 8763, 27.4 FROM districts WHERE district_name = 'Nyamasheke';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 23116, 3322, 14.4 FROM districts WHERE district_name = 'Nyanza';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 61918, 9670, 15.6 FROM districts WHERE district_name = 'Nyarugenge';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 20810, 5006, 24.1 FROM districts WHERE district_name = 'Nyaruguru';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 55826, 9882, 17.7 FROM districts WHERE district_name = 'Rubavu';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 31099, 6227, 20.0 FROM districts WHERE district_name = 'Ruhango';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 35313, 5622, 15.9 FROM districts WHERE district_name = 'Rulindo';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 38118, 9956, 26.1 FROM districts WHERE district_name = 'Rusizi';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 33196, 5637, 17.0 FROM districts WHERE district_name = 'Rutsiro';
INSERT INTO district_year_stats (district_id, survey_year, youth_labour_force, youth_unemployed, youth_unemp_rate)
SELECT district_id, 2024, 47796, 7482, 15.7 FROM districts WHERE district_name = 'Rwamagana';

COMMIT;

CREATE OR REPLACE PACKAGE pkg_predict AS
  PROCEDURE run_prediction (p_user_id NUMBER);
END pkg_predict;
/

CREATE OR REPLACE PACKAGE BODY pkg_predict AS

  PROCEDURE run_prediction (p_user_id NUMBER) IS
    v_last_year   NUMBER;
    v_target_year NUMBER;
    v_mae_ma      NUMBER;
    v_mae_lt      NUMBER;
    v_best        VARCHAR2(30);
    v_alerts      NUMBER;
  BEGIN
    pkg_access.check_access(p_user_id, 'RUN_PREDICTION');

    SELECT MAX(survey_year) INTO v_last_year FROM district_year_stats;
    v_target_year := v_last_year + 1;

    SELECT ROUND(AVG(ABS(f.ma - r.youth_unemp_rate)), 2),
           ROUND(AVG(ABS(f.lt - r.youth_unemp_rate)), 2)
    INTO v_mae_ma, v_mae_lt
    FROM (SELECT district_id,
                 AVG(youth_unemp_rate) AS ma,
                 REGR_INTERCEPT(youth_unemp_rate, survey_year)
                   + REGR_SLOPE(youth_unemp_rate, survey_year) * v_last_year AS lt
          FROM district_year_stats
          WHERE survey_year BETWEEN v_last_year - 2 AND v_last_year - 1
          GROUP BY district_id) f
    JOIN district_year_stats r ON r.district_id = f.district_id AND r.survey_year = v_last_year;

    IF v_mae_ma <= v_mae_lt THEN
      v_best := 'MOVING_AVERAGE';
    ELSE
      v_best := 'LINEAR_TREND';
    END IF;

    INSERT INTO prediction_eval (method, test_year, mae, is_chosen)
    VALUES ('MOVING_AVERAGE', v_last_year, v_mae_ma, CASE WHEN v_best = 'MOVING_AVERAGE' THEN 'Y' ELSE 'N' END);
    INSERT INTO prediction_eval (method, test_year, mae, is_chosen)
    VALUES ('LINEAR_TREND', v_last_year, v_mae_lt, CASE WHEN v_best = 'LINEAR_TREND' THEN 'Y' ELSE 'N' END);

    DELETE FROM district_alerts WHERE alert_type = 'RISING_UNEMPLOYMENT';
    DELETE FROM district_predictions WHERE target_year = v_target_year;

    INSERT INTO district_predictions (district_id, target_year, method, predicted_rate)
    SELECT district_id, v_target_year, v_best,
           ROUND(CASE WHEN v_best = 'MOVING_AVERAGE'
                      THEN AVG(CASE WHEN survey_year >= v_last_year - 1 THEN youth_unemp_rate END)
                      ELSE REGR_INTERCEPT(youth_unemp_rate, survey_year)
                           + REGR_SLOPE(youth_unemp_rate, survey_year) * v_target_year
                 END, 1)
    FROM district_year_stats
    GROUP BY district_id;

    SELECT COUNT(*) INTO v_alerts FROM district_alerts WHERE alert_type = 'RISING_UNEMPLOYMENT';
    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Test: predict ' || v_last_year || ' from ' || (v_last_year - 2) || '-' || (v_last_year - 1));
    DBMS_OUTPUT.PUT_LINE(RPAD('  MOVING_AVERAGE error (MAE) ', 34, '.') || ' ' || v_mae_ma || ' points');
    DBMS_OUTPUT.PUT_LINE(RPAD('  LINEAR_TREND error (MAE) ', 34, '.') || ' ' || v_mae_lt || ' points');
    DBMS_OUTPUT.PUT_LINE('Chosen method: ' || v_best || ' (lower error)');
    DBMS_OUTPUT.PUT_LINE('Predictions saved for ' || v_target_year || '. Alerts created: ' || v_alerts);
  END run_prediction;

END pkg_predict;
/

EXEC pkg_predict.run_prediction(5);

SELECT d.district_name, s22.youth_unemp_rate AS rate_2022, s23.youth_unemp_rate AS rate_2023,
       s24.youth_unemp_rate AS rate_2024, p.predicted_rate AS predicted_2025
FROM districts d
JOIN district_year_stats s22 ON s22.district_id = d.district_id AND s22.survey_year = 2022
JOIN district_year_stats s23 ON s23.district_id = d.district_id AND s23.survey_year = 2023
JOIN district_year_stats s24 ON s24.district_id = d.district_id AND s24.survey_year = 2024
JOIN district_predictions p ON p.district_id = d.district_id
ORDER BY p.predicted_rate DESC
FETCH FIRST 10 ROWS ONLY;

SELECT message FROM district_alerts ORDER BY alert_id FETCH FIRST 5 ROWS ONLY;

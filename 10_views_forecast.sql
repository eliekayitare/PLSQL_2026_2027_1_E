-- Views and forecasting (run as EQ_APP after 09_role_packages.sql).
--   A. Reporting views (Q1-Q5)
--   B. Damaging-event forecasting and method evaluation
--   C. Read-only v_ai_* views
-- Damaging = earthquake with magnitude >= 5.0 and depth < 70 km.

-- A. Question views

-- Q1: Which regions had the most damaging earthquakes (prepare first)?
CREATE OR REPLACE VIEW v_q1_damaging_by_region AS
SELECT g.region_name,
       COUNT(*)                                                         AS earthquakes,
       SUM(CASE WHEN e.magnitude >= 5 AND e.depth_km < 70 THEN 1 ELSE 0 END) AS damaging_events,
       MAX(e.magnitude)                                                 AS max_magnitude
FROM   earthquakes e
JOIN   regions g ON g.region_id = e.region_id
WHERE  e.event_type = 'earthquake'
GROUP  BY g.region_name;

-- Q2: Monthly number of M4.5+ earthquakes in the 10 busiest regions
CREATE OR REPLACE VIEW v_q2_monthly_trend_top10 AS
WITH top10 AS (
    SELECT region_id
    FROM   earthquakes
    WHERE  event_type = 'earthquake' AND magnitude >= 4.5
    GROUP  BY region_id
    ORDER  BY COUNT(*) DESC
    FETCH FIRST 10 ROWS ONLY
)
SELECT g.region_name,
       TRUNC(CAST(e.event_time AS DATE), 'MM') AS month_start,
       COUNT(*)                                AS m45_events
FROM   earthquakes e
JOIN   top10 t   ON t.region_id = e.region_id
JOIN   regions g ON g.region_id = e.region_id
WHERE  e.event_type = 'earthquake' AND e.magnitude >= 4.5
GROUP  BY g.region_name, TRUNC(CAST(e.event_time AS DATE), 'MM');

-- Q3: Earthquakes by depth class and magnitude class
CREATE OR REPLACE VIEW v_q3_depth_magnitude AS
SELECT dc.class_name           AS depth_class,
       mc.class_name           AS magnitude_class,
       COUNT(*)                AS earthquakes,
       ROUND(AVG(e.magnitude), 2) AS avg_magnitude,
       MAX(e.magnitude)        AS max_magnitude
FROM   earthquakes e
JOIN   depth_classes dc     ON dc.depth_class_id = e.depth_class_id
JOIN   magnitude_classes mc ON mc.mag_class_id   = e.mag_class_id
WHERE  e.event_type = 'earthquake'
GROUP  BY dc.class_name, mc.class_name, dc.depth_class_id, mc.mag_class_id;

-- Q4: High/Critical regions with unfinished or overdue preparedness plans
CREATE OR REPLACE VIEW v_q4_open_plans AS
SELECT g.region_name,
       k.risk_level,
       COUNT(p.plan_id)                                                          AS unfinished_plans,
       SUM(CASE WHEN p.due_date < TRUNC(SYSDATE) THEN 1 ELSE 0 END)              AS overdue_plans
FROM   region_risk k
JOIN   regions g                 ON g.region_id = k.region_id
JOIN   preparedness_plans p      ON p.region_id = k.region_id AND p.status <> 'COMPLETED'
WHERE  k.risk_level IN ('HIGH', 'CRITICAL')
GROUP  BY g.region_name, k.risk_level;

-- Monthly damaging events per region with zero-count months filled in.
-- Drops the latest month as it may be incomplete.
CREATE OR REPLACE VIEW v_monthly_damaging AS
WITH bounds AS (
    SELECT TRUNC(CAST(MIN(event_time) AS DATE), 'MM')                 AS first_m,
           ADD_MONTHS(TRUNC(CAST(MAX(event_time) AS DATE), 'MM'), -1) AS last_m
    FROM   earthquakes WHERE event_type = 'earthquake'
),
months AS (
    SELECT ADD_MONTHS(first_m, LEVEL - 1) AS month_start
    FROM   bounds
    CONNECT BY LEVEL <= MONTHS_BETWEEN(last_m, first_m) + 1
),
counts AS (
    SELECT region_id, TRUNC(CAST(event_time AS DATE), 'MM') AS month_start, COUNT(*) AS cnt
    FROM   earthquakes
    WHERE  event_type = 'earthquake' AND magnitude >= 5 AND depth_km < 70
    GROUP  BY region_id, TRUNC(CAST(event_time AS DATE), 'MM')
),
regs AS (      -- regions with enough history to forecast
    SELECT region_id FROM counts GROUP BY region_id HAVING SUM(cnt) >= 24
)
SELECT r.region_id, m.month_start, NVL(c.cnt, 0) AS cnt
FROM   regs r
CROSS  JOIN months m
LEFT   JOIN counts c ON c.region_id = r.region_id AND c.month_start = m.month_start;

-- B. Prediction
CREATE TABLE prediction_eval (
    eval_id         NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_prediction_eval PRIMARY KEY,
    method          VARCHAR2(30) NOT NULL,
    test_from       DATE         NOT NULL,
    test_months     NUMBER       NOT NULL,
    regions_tested  NUMBER       NOT NULL,
    mae             NUMBER(10,4) NOT NULL,
    is_chosen       CHAR(1)      DEFAULT 'N' NOT NULL CONSTRAINT ck_eval_chosen CHECK (is_chosen IN ('Y','N')),
    computed_at     TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL
);

-- Q5: how many damaging events should each region plan for next year?
CREATE OR REPLACE VIEW v_q5_forecast AS
SELECT g.region_name,
       f.method,
       ROUND(SUM(f.predicted_count), 1) AS next_12m,
       (SELECT SUM(m.cnt) FROM v_monthly_damaging m
        WHERE  m.region_id = f.region_id
        AND    m.month_start > ADD_MONTHS((SELECT MAX(month_start) FROM v_monthly_damaging), -12)) AS last_12m
FROM   forecasts f
JOIN   regions g ON g.region_id = f.region_id
GROUP  BY g.region_name, f.method, f.region_id;

CREATE OR REPLACE PACKAGE pkg_forecast AS
    -- Analyst: compare 2 methods on the last 12 months, then forecast 12 months ahead
    PROCEDURE run_forecast      (p_user_id IN NUMBER);
    -- Everyone: where the forecast says preparedness must increase
    PROCEDURE forecast_warnings (p_user_id IN NUMBER);
END pkg_forecast;
/

CREATE OR REPLACE PACKAGE BODY pkg_forecast AS

    c_ma   CONSTANT VARCHAR2(30) := 'MOVING_AVG_12M';
    c_reg  CONSTANT VARCHAR2(30) := 'LINEAR_REGRESSION';

    PROCEDURE run_forecast (p_user_id IN NUMBER) IS
        v_first    DATE;
        v_last     DATE;
        v_test     DATE;
        v_regions  NUMBER;
        v_mae_ma   NUMBER;
        v_mae_reg  NUMBER;
        v_method   VARCHAR2(30);

        -- Model parameters per region, fetched in one go with BULK COLLECT
        TYPE t_param IS RECORD (region_id NUMBER, ma NUMBER, a NUMBER, b NUMBER);
        TYPE t_param_tab IS TABLE OF t_param;
        l_params  t_param_tab;

        TYPE t_num_tab  IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
        TYPE t_date_tab IS TABLE OF DATE   INDEX BY PLS_INTEGER;
        l_region  t_num_tab;
        l_month   t_date_tab;
        l_pred    t_num_tab;
        n         PLS_INTEGER := 0;
    BEGIN
        pkg_security.begin_action(p_user_id, 'COMPUTE_RISK');

        SELECT MIN(month_start), MAX(month_start) INTO v_first, v_last FROM v_monthly_damaging;
        IF v_first IS NULL THEN
            RAISE_APPLICATION_ERROR(-20020, 'Not enough history to forecast.');
        END IF;
        v_test := ADD_MONTHS(v_last, -11);          -- last 12 months = test period

        -- 1. EVALUATE both methods on the SAME 12 test months, trained only on earlier data
        SELECT COUNT(DISTINCT region_id), AVG(ABS(ma_pred - cnt)), AVG(ABS(reg_pred - cnt))
        INTO   v_regions, v_mae_ma, v_mae_reg
        FROM (
            WITH s AS (
                SELECT region_id, month_start, cnt,
                       MONTHS_BETWEEN(month_start, v_first) AS t
                FROM   v_monthly_damaging
            ),
            train AS (SELECT * FROM s WHERE month_start < v_test),
            ma AS (
                SELECT region_id, AVG(cnt) AS p
                FROM   train WHERE month_start >= ADD_MONTHS(v_test, -12)
                GROUP  BY region_id
            ),
            rg AS (
                SELECT region_id, REGR_INTERCEPT(cnt, t) AS a, REGR_SLOPE(cnt, t) AS b
                FROM   train GROUP BY region_id
            )
            SELECT te.region_id, te.cnt,
                   ma.p                          AS ma_pred,
                   GREATEST(rg.a + rg.b * te.t, 0) AS reg_pred
            FROM   s te
            JOIN   ma ON ma.region_id = te.region_id
            JOIN   rg ON rg.region_id = te.region_id
            WHERE  te.month_start >= v_test
        );

        v_method := CASE WHEN v_mae_reg < v_mae_ma THEN c_reg ELSE c_ma END;

        DELETE FROM prediction_eval;
        INSERT INTO prediction_eval (method, test_from, test_months, regions_tested, mae, is_chosen)
        VALUES (c_ma,  v_test, 12, v_regions, v_mae_ma,  CASE WHEN v_method = c_ma  THEN 'Y' ELSE 'N' END);
        INSERT INTO prediction_eval (method, test_from, test_months, regions_tested, mae, is_chosen)
        VALUES (c_reg, v_test, 12, v_regions, v_mae_reg, CASE WHEN v_method = c_reg THEN 'Y' ELSE 'N' END);

        -- 2. FORECAST the next 12 months with the better method, trained on ALL months
        SELECT region_id,
               AVG(CASE WHEN month_start > ADD_MONTHS(v_last, -12) THEN cnt END),
               REGR_INTERCEPT(cnt, MONTHS_BETWEEN(month_start, v_first)),
               REGR_SLOPE    (cnt, MONTHS_BETWEEN(month_start, v_first))
        BULK COLLECT INTO l_params
        FROM   v_monthly_damaging
        GROUP  BY region_id;

        FOR i IN 1 .. l_params.COUNT LOOP
            FOR k IN 1 .. 12 LOOP
                n := n + 1;
                l_region(n) := l_params(i).region_id;
                l_month(n)  := ADD_MONTHS(v_last, k);
                IF v_method = c_ma THEN
                    l_pred(n) := ROUND(l_params(i).ma, 2);
                ELSE
                    l_pred(n) := ROUND(GREATEST(l_params(i).a + l_params(i).b *
                                       MONTHS_BETWEEN(ADD_MONTHS(v_last, k), v_first), 0), 2);
                END IF;
            END LOOP;
        END LOOP;

        DELETE FROM forecasts;
        FORALL i IN 1 .. n
            INSERT INTO forecasts (region_id, forecast_month, method, predicted_count)
            VALUES (l_region(i), l_month(i), v_method, l_pred(i));
        COMMIT;

        pkg_ui.header('Forecast of damaging earthquakes per month');
        pkg_ui.kv('Test period', TO_CHAR(v_test, 'YYYY-MM') || ' to ' || TO_CHAR(v_last, 'YYYY-MM') ||
                                 ' (' || v_regions || ' regions)');
        pkg_ui.kv('MAE moving average', TO_CHAR(v_mae_ma,  'FM990.000') || ' events/month');
        pkg_ui.kv('MAE linear regression', TO_CHAR(v_mae_reg, 'FM990.000') || ' events/month');
        pkg_ui.sep;
        pkg_ui.kv('Method used', v_method || ' (lower error)');
        pkg_ui.kv('Forecast rows saved', n || ' (' || l_params.COUNT || ' regions x 12 months)');
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN ROLLBACK; pkg_security.end_action; RAISE;
    END run_forecast;

    PROCEDURE forecast_warnings (p_user_id IN NUMBER) IS
        v_found BOOLEAN := FALSE;
        v_high  NUMBER  := pkg_rules.c_high_per_year;
    BEGIN
        pkg_security.begin_action(p_user_id, 'VIEW_REPORTS');
        pkg_ui.header('Preparedness warnings from the forecast (next 12 months)');
        DBMS_OUTPUT.PUT_LINE(RPAD('REGION', 26) || LPAD('LAST 12M', 10) || LPAD('NEXT 12M', 10) ||
                             '  ' || RPAD('RISK', 10) || 'WARNING');
        pkg_ui.sep;
        FOR r IN (
            SELECT g.region_name, q.last_12m, q.next_12m, NVL(k.risk_level, '-') AS risk_level
            FROM   v_q5_forecast q
            JOIN   regions g ON g.region_name = q.region_name
            LEFT   JOIN region_risk k ON k.region_id = g.region_id
            WHERE  q.next_12m >= v_high OR q.next_12m > q.last_12m
            ORDER  BY q.next_12m DESC
            FETCH FIRST 15 ROWS ONLY
        ) LOOP
            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(RPAD(SUBSTR(r.region_name, 1, 25), 26) ||
                LPAD(r.last_12m, 10) || LPAD(TO_CHAR(r.next_12m, 'FM9990.0'), 10) || '  ' ||
                RPAD(r.risk_level, 10) ||
                CASE WHEN r.next_12m > r.last_12m THEN 'RISING - increase preparedness'
                     ELSE 'HIGH NEED - keep plans active' END);
        END LOOP;
        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No warnings. Run pkg_forecast.run_forecast first.');
        END IF;
        pkg_security.end_action;
    EXCEPTION
        WHEN OTHERS THEN pkg_security.end_action; RAISE;
    END forecast_warnings;

END pkg_forecast;
/

-- ---------------------------------------------------------------------
-- C. AI VIEWS (read-only, for EQ_READER)
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_ai_region_stats AS
SELECT g.region_name,
       COUNT(*)                                                           AS earthquakes,
       SUM(CASE WHEN e.magnitude >= 5 AND e.depth_km < 70 THEN 1 ELSE 0 END) AS damaging_events,
       MAX(e.magnitude)                                                   AS max_magnitude,
       TO_CHAR(MIN(e.event_time), 'YYYY-MM-DD')                           AS first_event,
       TO_CHAR(MAX(e.event_time), 'YYYY-MM-DD')                           AS last_event,
       MAX(k.risk_level)                                                  AS risk_level
FROM   earthquakes e
JOIN   regions g          ON g.region_id = e.region_id
LEFT   JOIN region_risk k ON k.region_id = e.region_id
WHERE  e.event_type = 'earthquake'
GROUP  BY g.region_name;

CREATE OR REPLACE VIEW v_ai_yearly_counts AS
SELECT g.region_name,
       EXTRACT(YEAR FROM e.event_time) AS year,
       COUNT(*)                        AS earthquakes,
       SUM(CASE WHEN e.magnitude >= 5 THEN 1 ELSE 0 END) AS m5_plus,
       MAX(e.magnitude)                AS max_magnitude
FROM   earthquakes e
JOIN   regions g ON g.region_id = e.region_id
WHERE  e.event_type = 'earthquake'
GROUP  BY g.region_name, EXTRACT(YEAR FROM e.event_time);

CREATE OR REPLACE VIEW v_ai_strong_events AS
SELECT TO_CHAR(e.event_time, 'YYYY-MM-DD HH24:MI') AS event_time_utc,
       g.region_name, e.place_text, e.magnitude, e.depth_km,
       dc.class_name AS depth_class
FROM   earthquakes e
JOIN   regions g        ON g.region_id = e.region_id
LEFT   JOIN depth_classes dc ON dc.depth_class_id = e.depth_class_id
WHERE  e.event_type = 'earthquake' AND e.magnitude >= 6;

CREATE OR REPLACE VIEW v_ai_forecast AS
SELECT region_name, method, next_12m AS expected_damaging_next_12_months,
       last_12m AS damaging_last_12_months
FROM   v_q5_forecast;

CREATE OR REPLACE VIEW v_ai_open_plans AS
SELECT region_name, risk_level, unfinished_plans, overdue_plans FROM v_q4_open_plans;

-- EQ_READER may only SELECT from these views: it can never change data
GRANT SELECT ON v_ai_region_stats  TO eq_reader;
GRANT SELECT ON v_ai_yearly_counts TO eq_reader;
GRANT SELECT ON v_ai_strong_events TO eq_reader;
GRANT SELECT ON v_ai_forecast      TO eq_reader;
GRANT SELECT ON v_ai_open_plans    TO eq_reader;

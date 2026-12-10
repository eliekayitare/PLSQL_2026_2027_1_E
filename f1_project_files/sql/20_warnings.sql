CREATE OR REPLACE VIEW v_failure_warnings AS
SELECT fp.target_year,
       fp.target_round,
       k.constructor_id,
       k.name AS constructor_name,
       c.circuit_id,
       c.name AS circuit_name,
       MAX(CASE WHEN fp.method_name = 'LOGISTIC_REGRESSION' THEN fp.failure_probability END) AS logistic_probability,
       MAX(CASE WHEN fp.method_name = 'LOGISTIC_REGRESSION' THEN fp.risk_level END) AS logistic_risk,
       MAX(CASE WHEN fp.method_name = 'MOVING_AVERAGE' THEN fp.failure_probability END) AS moving_avg_probability
FROM failure_predictions fp
JOIN constructors k ON k.constructor_id = fp.constructor_id
JOIN circuits c ON c.circuit_id = fp.circuit_id
GROUP BY fp.target_year, fp.target_round, k.constructor_id, k.name, c.circuit_id, c.name;

CREATE OR REPLACE PACKAGE pkg_warnings AS
    PROCEDURE show_risk_warnings (p_username IN VARCHAR2, p_year IN NUMBER DEFAULT 2023);
END pkg_warnings;
/

CREATE OR REPLACE PACKAGE BODY pkg_warnings AS

    PROCEDURE show_risk_warnings (p_username IN VARCHAR2, p_year IN NUMBER DEFAULT 2023) IS
        v_cons  app_users.constructor_id%TYPE;
        v_count NUMBER := 0;
    BEGIN
        pkg_security.check_access(p_username, 'VIEW_RELIABILITY');

        SELECT constructor_id INTO v_cons
        FROM app_users
        WHERE LOWER(username) = LOWER(TRIM(p_username));

        DBMS_OUTPUT.PUT_LINE('HIGH RISK MECHANICAL FAILURE WARNINGS, season ' || p_year ||
                             ' (user ' || LOWER(TRIM(p_username)) || ')');
        DBMS_OUTPUT.PUT_LINE(RPAD('Round', 7) || RPAD('Constructor', 16) || RPAD('Circuit', 38) ||
                             RPAD('Logistic', 10) || 'Moving avg');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));

        FOR r IN (SELECT target_round, constructor_name, circuit_name,
                         logistic_probability, moving_avg_probability
                  FROM v_failure_warnings
                  WHERE target_year = p_year
                    AND logistic_risk = 'HIGH'
                    AND (v_cons IS NULL OR constructor_id = v_cons)
                  ORDER BY logistic_probability DESC, target_round) LOOP
            v_count := v_count + 1;
            DBMS_OUTPUT.PUT_LINE(RPAD(r.target_round, 7) ||
                                 RPAD(r.constructor_name, 16) ||
                                 RPAD(r.circuit_name, 38) ||
                                 RPAD(TO_CHAR(100 * r.logistic_probability, 'FM0.0') || '%', 10) ||
                                 TO_CHAR(100 * r.moving_avg_probability, 'FM0.0') || '%');
        END LOOP;

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No HIGH risk warnings for this user and season.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
            DBMS_OUTPUT.PUT_LINE(v_count || ' HIGH risk warning(s). Probabilities are per car per race.');
        END IF;
    END show_risk_warnings;

END pkg_warnings;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('V_FAILURE_WARNINGS', 'PKG_WARNINGS')
ORDER BY object_name, object_type;

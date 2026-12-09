SET SERVEROUTPUT ON
DECLARE
    v_alerts   NUMBER;
    v_notices  NUMBER;
    v_high     NUMBER;

    PROCEDURE snap (p_label IN VARCHAR2) IS
    BEGIN
        SELECT COUNT(*) INTO v_alerts FROM safety_alerts;
        SELECT COUNT(*) INTO v_notices FROM tech_notices;
        SELECT COUNT(*) INTO v_high FROM circuits WHERE risk_status = 'HIGH_RISK';
        DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 22) || 'alerts=' || RPAD(v_alerts, 5) ||
                             'notices=' || RPAD(v_notices, 5) || 'high_risk_circuits=' || v_high);
    END snap;
BEGIN
    snap('BEFORE');

    UPDATE race_results
    SET status_id = status_id
    WHERE race_id IN (SELECT race_id FROM races WHERE season_year BETWEEN 1980 AND 1989);
    DBMS_OUTPUT.PUT_LINE('Rows touched in 1980-1989: ' || SQL%ROWCOUNT);

    snap('AFTER (rules fired)');

    DBMS_OUTPUT.PUT_LINE('--- top 3 safety alerts ---');
    FOR r IN (SELECT * FROM (
                  SELECT c.name AS circuit, ra.season_year, a.starters, a.collisions, a.collision_rate
                  FROM safety_alerts a
                  JOIN circuits c ON c.circuit_id = a.circuit_id
                  JOIN races ra ON ra.race_id = a.race_id
                  ORDER BY a.collision_rate DESC)
              WHERE ROWNUM <= 3) LOOP
        DBMS_OUTPUT.PUT_LINE(r.circuit || ' ' || r.season_year || ': ' || r.collisions || '/' ||
                             r.starters || ' = ' || r.collision_rate || ' percent');
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- top 3 technical notices ---');
    FOR r IN (SELECT * FROM (
                  SELECT k.name AS team, ra.season_year, ra.round_no, n.failure_count
                  FROM tech_notices n
                  JOIN constructors k ON k.constructor_id = n.constructor_id
                  JOIN races ra ON ra.race_id = n.race_id
                  ORDER BY n.failure_count DESC, ra.season_year)
              WHERE ROWNUM <= 3) LOOP
        DBMS_OUTPUT.PUT_LINE(r.team || ' ' || r.season_year || ' round ' || r.round_no ||
                             ': ' || r.failure_count || ' failures in 5 races');
    END LOOP;

    ROLLBACK;
    snap('AFTER ROLLBACK');
END;
/

CREATE OR REPLACE TRIGGER trg_rule_v_circuit_risk
FOR INSERT OR UPDATE OF status_id ON race_results
COMPOUND TRIGGER

    c_max_collision_pct CONSTANT NUMBER := 25;

    TYPE t_flags IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_races t_flags;

    AFTER EACH ROW IS
    BEGIN
        g_races(:NEW.race_id) := 1;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_race     NUMBER;
        v_circuit  circuits.circuit_id%TYPE;
        v_starters NUMBER;
        v_coll     NUMBER;
        v_exists   NUMBER;
    BEGIN
        v_race := g_races.FIRST;
        WHILE v_race IS NOT NULL LOOP
            SELECT COUNT(*),
                   NVL(SUM(CASE WHEN s.status_category = 'COLLISION' THEN 1 ELSE 0 END), 0)
            INTO v_starters, v_coll
            FROM race_results r
            JOIN status_codes s ON s.status_id = r.status_id
            WHERE r.race_id = v_race
              AND r.status_id NOT IN (54, 136);

            IF v_starters > 0 AND v_coll * 100 > v_starters * c_max_collision_pct THEN
                SELECT circuit_id INTO v_circuit FROM races WHERE race_id = v_race;

                UPDATE circuits
                SET risk_status = 'HIGH_RISK'
                WHERE circuit_id = v_circuit
                  AND risk_status <> 'HIGH_RISK';

                SELECT COUNT(*) INTO v_exists
                FROM safety_alerts
                WHERE race_id = v_race AND alert_type = 'HIGH_RISK';

                IF v_exists = 0 THEN
                    INSERT INTO safety_alerts
                        (circuit_id, race_id, alert_type, starters, collisions, collision_rate, message)
                    VALUES
                        (v_circuit, v_race, 'HIGH_RISK', v_starters, v_coll,
                         ROUND(v_coll * 100 / v_starters, 2),
                         'Circuit flagged HIGH_RISK: ' || v_coll || ' of ' || v_starters ||
                         ' starters had a collision (above ' || c_max_collision_pct || ' percent).');
                END IF;
            END IF;

            v_race := g_races.NEXT(v_race);
        END LOOP;
        g_races.DELETE;
    END AFTER STATEMENT;

END trg_rule_v_circuit_risk;
/

CREATE OR REPLACE TRIGGER trg_rule_vi_tech_notice
FOR INSERT OR UPDATE OF status_id ON race_results
COMPOUND TRIGGER

    c_window_races CONSTANT NUMBER := 5;
    c_min_failures CONSTANT NUMBER := 3;

    TYPE t_pairs IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    g_pairs t_pairs;

    AFTER EACH ROW IS
    BEGIN
        g_pairs(:NEW.constructor_id * 100000 + :NEW.race_id) := 1;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_key    NUMBER;
        v_cons   NUMBER;
        v_race   NUMBER;
        v_date   DATE;
        v_fail   NUMBER;
        v_exists NUMBER;
    BEGIN
        v_key := g_pairs.FIRST;
        WHILE v_key IS NOT NULL LOOP
            v_cons := TRUNC(v_key / 100000);
            v_race := MOD(v_key, 100000);

            SELECT race_date INTO v_date FROM races WHERE race_id = v_race;

            SELECT COUNT(*) INTO v_fail
            FROM race_results r
            JOIN status_codes s ON s.status_id = r.status_id
            WHERE r.constructor_id = v_cons
              AND s.status_category IN ('ENGINE', 'GEARBOX', 'BRAKES', 'SUSPENSION')
              AND r.race_id IN (
                    SELECT race_id
                    FROM (SELECT DISTINCT rr.race_id, ra.race_date
                          FROM race_results rr
                          JOIN races ra ON ra.race_id = rr.race_id
                          WHERE rr.constructor_id = v_cons
                            AND ra.race_date <= v_date
                          ORDER BY ra.race_date DESC)
                    WHERE ROWNUM <= c_window_races);

            IF v_fail >= c_min_failures THEN
                SELECT COUNT(*) INTO v_exists
                FROM tech_notices
                WHERE constructor_id = v_cons AND race_id = v_race;

                IF v_exists = 0 THEN
                    INSERT INTO tech_notices
                        (constructor_id, race_id, failure_count, window_races, message)
                    VALUES
                        (v_cons, v_race, v_fail, c_window_races,
                         'Technical notice: ' || v_fail ||
                         ' engine, gearbox, brake or suspension failures in the last ' || c_window_races || ' races.');
                END IF;
            END IF;

            v_key := g_pairs.NEXT(v_key);
        END LOOP;
        g_pairs.DELETE;
    END AFTER STATEMENT;

END trg_rule_vi_tech_notice;
/

SELECT trigger_name, triggering_event, table_name, status
FROM user_triggers
ORDER BY trigger_name;

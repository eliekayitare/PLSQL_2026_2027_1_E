-- ============================================================================
-- Student Name : IZERE UMWALI CHRISTA
-- Student ID   : 28285
-- File         : 03_gympulse_package.sql (Specification & Body)
-- Project      : GymPulse Rwanda (INSY 8311 Final Project)
-- Purpose      : Automated workout recommendations & routine check package spec
-- ============================================================================

SET DEFINE OFF;

CREATE OR REPLACE PACKAGE gp_gympulse_pkg AS
    e_member_not_found EXCEPTION;
    e_invalid_routine  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_member_not_found, -20101);
    PRAGMA EXCEPTION_INIT(e_invalid_routine,  -20102);

    FUNCTION fn_recommend_focus(
        p_visit_per_week  IN NUMBER,
        p_avg_time_in_gym IN NUMBER,
        p_age             IN NUMBER
    ) RETURN VARCHAR2 DETERMINISTIC;

    FUNCTION fn_recommend_routine_summary(
        p_member_id IN gp_members.member_id%TYPE
    ) RETURN VARCHAR2;

    PROCEDURE pr_generate_workout_plan(
        p_member_id   IN  gp_members.member_id%TYPE,
        p_rec_id      OUT NUMBER,
        p_plan_notes  OUT VARCHAR2
    );

    PROCEDURE pr_run_routine_check(
        p_member_id      IN  gp_members.member_id%TYPE,
        p_routine_status OUT VARCHAR2,
        p_check_message  OUT VARCHAR2
    );

    PROCEDURE pr_batch_routine_audit(
        p_limit_rows    IN  NUMBER DEFAULT 50,
        p_checked_count OUT NUMBER,
        p_flagged_count OUT NUMBER
    );
END gp_gympulse_pkg;
/

CREATE OR REPLACE PACKAGE BODY gp_gympulse_pkg AS

    FUNCTION fn_recommend_focus(
        p_visit_per_week  IN NUMBER,
        p_avg_time_in_gym IN NUMBER,
        p_age             IN NUMBER
    ) RETURN VARCHAR2 DETERMINISTIC IS
        v_visits NUMBER := NVL(p_visit_per_week, 1);
        v_mins   NUMBER := NVL(p_avg_time_in_gym, 60);
        v_age    NUMBER := NVL(p_age, 30);
    BEGIN
        IF v_age >= 55 OR v_mins < 30 THEN
            RETURN 'Mobility & Low-Impact Cardio';
        ELSIF v_visits >= 4 AND v_mins >= 55 THEN
            RETURN 'Strength & Hypertrophy Split';
        ELSIF v_visits <= 2 THEN
            RETURN 'Full-Body Circuit & Cardio';
        ELSE
            RETURN 'Balanced Strength & Conditioning';
        END IF;
    END fn_recommend_focus;

    FUNCTION fn_recommend_routine_summary(
        p_member_id IN gp_members.member_id%TYPE
    ) RETURN VARCHAR2 IS
        v_visits gp_members.visit_per_week%TYPE;
        v_mins   gp_members.avg_time_in_gym%TYPE;
        v_age    gp_members.age%TYPE;
        v_focus  VARCHAR2(100);
        v_sets   NUMBER;
    BEGIN
        SELECT visit_per_week, avg_time_in_gym, age
          INTO v_visits, v_mins, v_age
          FROM gp_members
         WHERE member_id = p_member_id;

        v_focus := fn_recommend_focus(v_visits, v_mins, v_age);
        v_sets  := CASE
                       WHEN NVL(v_visits, 1) >= 4 THEN 4
                       WHEN NVL(v_visits, 1) = 3 THEN 3
                       ELSE 2
                   END;

        RETURN v_focus || ' | Target: ' || NVL(v_visits, 1) || 'x/wk, ' ||
               v_sets || ' sets/exercise, ~' || LEAST(90, GREATEST(25, NVL(v_mins, 60))) || ' mins';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_member_not_found;
    END fn_recommend_routine_summary;

    PROCEDURE pr_generate_workout_plan(
        p_member_id   IN  gp_members.member_id%TYPE,
        p_rec_id      OUT NUMBER,
        p_plan_notes  OUT VARCHAR2
    ) IS
        v_visits      gp_members.visit_per_week%TYPE;
        v_mins        gp_members.avg_time_in_gym%TYPE;
        v_age         gp_members.age%TYPE;
        v_sauna       gp_members.uses_sauna%TYPE;
        v_drink       gp_members.fav_drink%TYPE;
        v_dominant    VARCHAR2(100);
        v_suggested   VARCHAR2(100);
        v_reason      VARCHAR2(400);
        v_week_ref    DATE := TRUNC(SYSDATE, 'IW');
        v_existing_id gp_workout_recommendations.recommendation_id%TYPE;
    BEGIN
        SELECT visit_per_week, avg_time_in_gym, age, uses_sauna, fav_drink
          INTO v_visits, v_mins, v_age, v_sauna, v_drink
          FROM gp_members
         WHERE member_id = p_member_id;

        v_dominant  := CASE WHEN NVL(v_visits, 1) <= 2 THEN 'Cardio & Light Conditioning'
                            ELSE 'General Gym Routine' END;
        v_suggested := fn_recommend_focus(v_visits, v_mins, v_age);
        v_reason    := 'Auto routine for ' || NVL(v_visits, 1) || ' visits/wk, ' ||
                       NVL(v_mins, 60) || ' avg mins, age ' || NVL(v_age, 30) ||
                       CASE WHEN v_sauna = 'YES' THEN ', includes post-workout sauna recovery' ELSE '' END ||
                       CASE WHEN v_drink IS NOT NULL THEN ', hydration: ' || v_drink ELSE '' END;

        BEGIN
            SELECT recommendation_id
              INTO v_existing_id
              FROM gp_workout_recommendations
             WHERE member_id = p_member_id
               AND week_reference = v_week_ref;

            p_rec_id := v_existing_id;

            UPDATE gp_workout_recommendations
               SET dominant_focus    = v_dominant,
                   suggested_focus   = v_suggested,
                   suggestion_reason = v_reason,
                   generated_at      = SYSTIMESTAMP
             WHERE recommendation_id = p_rec_id;

            INSERT INTO gp_audit_log (
                audit_id, actor_user, actor_role, table_name, record_id,
                action_type, old_value, new_value, event_time
            ) VALUES (
                gp_audit_seq.NEXTVAL, USER, 'SYSTEM_PKG', 'GP_WORKOUT_RECOMMENDATIONS', p_rec_id,
                'UPDATE', 'Week=' || TO_CHAR(v_week_ref, 'YYYY-MM-DD'),
                'Focus=' || v_suggested || ';Week=' || TO_CHAR(v_week_ref, 'YYYY-MM-DD'), SYSTIMESTAMP
            );

            p_plan_notes := 'Rec #' || p_rec_id || ' refreshed: ' || v_suggested || ' (Week of ' || TO_CHAR(v_week_ref, 'YYYY-MM-DD') || ')';
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                SELECT gp_rec_seq.NEXTVAL INTO p_rec_id FROM dual;

                INSERT INTO gp_workout_recommendations (
                    recommendation_id, member_id, week_reference,
                    dominant_focus, suggested_focus, suggestion_reason, generated_at
                ) VALUES (
                    p_rec_id, p_member_id, v_week_ref,
                    v_dominant, v_suggested, v_reason, SYSTIMESTAMP
                );

                INSERT INTO gp_audit_log (
                    audit_id, actor_user, actor_role, table_name, record_id,
                    action_type, old_value, new_value, event_time
                ) VALUES (
                    gp_audit_seq.NEXTVAL, USER, 'SYSTEM_PKG', 'GP_WORKOUT_RECOMMENDATIONS', p_rec_id,
                    'INSERT', NULL, 'Focus=' || v_suggested || ';Week=' || TO_CHAR(v_week_ref, 'YYYY-MM-DD'), SYSTIMESTAMP
                );

                p_plan_notes := 'Rec #' || p_rec_id || ' created: ' || v_suggested || ' (Week of ' || TO_CHAR(v_week_ref, 'YYYY-MM-DD') || ')';
        END;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_member_not_found;
    END pr_generate_workout_plan;

    PROCEDURE pr_run_routine_check(
        p_member_id      IN  gp_members.member_id%TYPE,
        p_routine_status OUT VARCHAR2,
        p_check_message  OUT VARCHAR2
    ) IS
        v_visits gp_members.visit_per_week%TYPE;
        v_status gp_members.member_status%TYPE;
        v_end_dt gp_members.membership_end_date%TYPE;
        v_days_left NUMBER;
    BEGIN
        SELECT visit_per_week, member_status, membership_end_date
          INTO v_visits, v_status, v_end_dt
          FROM gp_members
         WHERE member_id = p_member_id;

        v_days_left := TRUNC(v_end_dt) - TRUNC(SYSDATE);

        IF v_status = 'EXPIRED' OR v_days_left < 0 THEN
            p_routine_status := 'MEMBERSHIP_EXPIRED';
            p_check_message  := 'Membership expired on ' || TO_CHAR(v_end_dt, 'YYYY-MM-DD') || '; renewal required.';
        ELSIF v_days_left <= 7 THEN
            p_routine_status := 'EXPIRING_SOON';
            p_check_message  := 'Membership expires in ' || v_days_left || ' day(s) (' || TO_CHAR(v_end_dt, 'YYYY-MM-DD') || ').';
        ELSIF NVL(v_visits, 0) < 2 THEN
            p_routine_status := 'UNDER_ATTENDING';
            p_check_message  := 'Low weekly frequency (' || NVL(v_visits, 0) || ' visits/wk); target at least 2-3 sessions/wk.';
        ELSE
            p_routine_status := 'ON_TRACK';
            p_check_message  := 'Routine on track (' || NVL(v_visits, 0) || ' visits/wk, ' || v_days_left || ' days remaining).';
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE e_member_not_found;
    END pr_run_routine_check;

    PROCEDURE pr_batch_routine_audit(
        p_limit_rows    IN  NUMBER DEFAULT 50,
        p_checked_count OUT NUMBER,
        p_flagged_count OUT NUMBER
    ) IS
        v_status  VARCHAR2(30);
        v_message VARCHAR2(400);
        v_rec_id  NUMBER;
        v_notes   VARCHAR2(400);

        CURSOR c_members IS
            SELECT member_id
              FROM gp_members
             ORDER BY member_id
             FETCH FIRST GREATEST(1, NVL(p_limit_rows, 50)) ROWS ONLY;
    BEGIN
        p_checked_count := 0;
        p_flagged_count := 0;

        FOR r_mem IN c_members LOOP
            p_checked_count := p_checked_count + 1;

            pr_run_routine_check(
                p_member_id      => r_mem.member_id,
                p_routine_status => v_status,
                p_check_message  => v_message
            );

            IF v_status IN ('UNDER_ATTENDING', 'EXPIRING_SOON', 'MEMBERSHIP_EXPIRED') THEN
                p_flagged_count := p_flagged_count + 1;
            END IF;

            IF v_status = 'ON_TRACK' OR v_status = 'UNDER_ATTENDING' THEN
                pr_generate_workout_plan(
                    p_member_id  => r_mem.member_id,
                    p_rec_id     => v_rec_id,
                    p_plan_notes => v_notes
                );
            END IF;
        END LOOP;

        COMMIT;
    END pr_batch_routine_audit;

END gp_gympulse_pkg;
/

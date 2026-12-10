-- ============================================================================
-- Student Name : IZERE UMWALI CHRISTA
-- Student ID   : 28285
-- Purpose      : Clean 15,004 staging rows into GP_MEMBERS and log bad rows
--                using BULK COLLECT + FORALL
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET DEFINE OFF;

DECLARE
    CURSOR c_stg IS
        SELECT id, gender, birthday, age, abonoment_type,
               visit_per_week, days_per_week, avg_time_check_in,
               avg_time_check_out, avg_time_in_gym, drink_abo, fav_drink,
               name_personal_trainer, uses_sauna
        FROM staging_gym_members;

    TYPE t_stg_row IS RECORD (
        id                    staging_gym_members.id%TYPE,
        gender                staging_gym_members.gender%TYPE,
        birthday              staging_gym_members.birthday%TYPE,
        age                   staging_gym_members.age%TYPE,
        abonoment_type        staging_gym_members.abonoment_type%TYPE,
        visit_per_week        staging_gym_members.visit_per_week%TYPE,
        days_per_week         staging_gym_members.days_per_week%TYPE,
        avg_time_check_in     staging_gym_members.avg_time_check_in%TYPE,
        avg_time_check_out    staging_gym_members.avg_time_check_out%TYPE,
        avg_time_in_gym       staging_gym_members.avg_time_in_gym%TYPE,
        drink_abo             staging_gym_members.drink_abo%TYPE,
        fav_drink             staging_gym_members.fav_drink%TYPE,
        name_personal_trainer staging_gym_members.name_personal_trainer%TYPE,
        uses_sauna            staging_gym_members.uses_sauna%TYPE
    );
    TYPE t_stg_tab IS TABLE OF t_stg_row;
    v_stg_rows t_stg_tab;

    TYPE t_mem_tab IS TABLE OF gp_members%ROWTYPE;
    v_clean_members t_mem_tab := t_mem_tab();

    TYPE t_rej_tab IS TABLE OF gp_rejected_staging_rows%ROWTYPE;
    v_rej_rows t_rej_tab := t_rej_tab();

    v_tier_std_id  NUMBER;
    v_tier_prm_id  NUMBER;
    v_tier_vip_id  NUMBER;
    v_tier_id      NUMBER;
    v_bday_trunc   DATE;
    v_start_dt     DATE;
    v_end_dt       DATE;
    v_age_calc     NUMBER;
    v_gender_clean VARCHAR2(15);
    v_drink_clean  VARCHAR2(120);
    v_reason       VARCHAR2(400);
    v_batch_id     VARCHAR2(40) := 'BATCH_' || TO_CHAR(SYSDATE, 'YYYYMMDD_HH24MISS');
    v_total_read   NUMBER := 0;
BEGIN
    DELETE FROM gp_rejected_staging_rows;
    DELETE FROM gp_members;

    SELECT tier_id INTO v_tier_std_id FROM gp_membership_tiers WHERE tier_name = 'Standard';
    SELECT tier_id INTO v_tier_prm_id FROM gp_membership_tiers WHERE tier_name = 'Premium';
    SELECT tier_id INTO v_tier_vip_id FROM gp_membership_tiers WHERE tier_name = 'VIP';

    OPEN c_stg;
    LOOP
        FETCH c_stg BULK COLLECT INTO v_stg_rows LIMIT 2000;
        EXIT WHEN v_stg_rows.COUNT = 0;

        FOR i IN 1 .. v_stg_rows.COUNT LOOP
            v_total_read := v_total_read + 1;
            v_reason := NULL;
            v_tier_id := NULL;

            IF UPPER(TRIM(v_stg_rows(i).gender)) IN ('MALE', 'M') THEN
                v_gender_clean := 'Male';
            ELSIF UPPER(TRIM(v_stg_rows(i).gender)) IN ('FEMALE', 'F') THEN
                v_gender_clean := 'Female';
            ELSIF v_stg_rows(i).gender IS NULL OR TRIM(v_stg_rows(i).gender) = '' THEN
                v_reason := 'Missing gender';
            ELSE
                v_gender_clean := 'Other';
            END IF;

            IF v_reason IS NULL AND v_stg_rows(i).birthday IS NULL THEN
                v_reason := 'Missing birthday';
            END IF;

            IF v_reason IS NULL THEN
                v_bday_trunc := TRUNC(v_stg_rows(i).birthday);
                v_age_calc := NVL(v_stg_rows(i).age, FLOOR(MONTHS_BETWEEN(TRUNC(SYSDATE), v_bday_trunc) / 12));
                IF v_age_calc < 16 OR v_age_calc > 110 THEN
                    v_reason := 'Age outside 16-110: ' || v_age_calc;
                END IF;
            END IF;

            IF v_reason IS NULL THEN
                IF UPPER(TRIM(v_stg_rows(i).abonoment_type)) = 'STANDARD' THEN
                    v_tier_id := v_tier_std_id;
                ELSIF UPPER(TRIM(v_stg_rows(i).abonoment_type)) = 'PREMIUM' THEN
                    v_tier_id := v_tier_prm_id;
                ELSIF UPPER(TRIM(v_stg_rows(i).abonoment_type)) = 'VIP' THEN
                    v_tier_id := v_tier_vip_id;
                ELSE
                    v_reason := 'Invalid tier: ' || NVL(v_stg_rows(i).abonoment_type, 'NULL');
                END IF;
            END IF;

            IF v_reason IS NULL THEN
                IF NVL(v_stg_rows(i).avg_time_in_gym, 60) < 5 OR NVL(v_stg_rows(i).avg_time_in_gym, 60) > 600 THEN
                    v_reason := 'Invalid avg_time_in_gym: ' || NVL(TO_CHAR(v_stg_rows(i).avg_time_in_gym), 'NULL');
                END IF;
            END IF;

            IF v_reason IS NOT NULL THEN
                v_rej_rows.EXTEND;
                v_rej_rows(v_rej_rows.COUNT).reject_id     := gp_reject_seq.NEXTVAL;
                v_rej_rows(v_rej_rows.COUNT).batch_id      := v_batch_id;
                v_rej_rows(v_rej_rows.COUNT).staging_id    := v_stg_rows(i).id;
                v_rej_rows(v_rej_rows.COUNT).raw_gender    := v_stg_rows(i).gender;
                v_rej_rows(v_rej_rows.COUNT).raw_birthday  := TO_CHAR(v_stg_rows(i).birthday, 'YYYY-MM-DD');
                v_rej_rows(v_rej_rows.COUNT).raw_age       := v_stg_rows(i).age;
                v_rej_rows(v_rej_rows.COUNT).raw_tier      := v_stg_rows(i).abonoment_type;
                v_rej_rows(v_rej_rows.COUNT).reject_reason := v_reason;
                v_rej_rows(v_rej_rows.COUNT).rejected_at   := SYSTIMESTAMP;
            ELSE
                v_start_dt := TRUNC(GREATEST(ADD_MONTHS(v_bday_trunc, 16 * 12), TRUNC(SYSDATE) - MOD(v_stg_rows(i).id, 150)));
                IF MOD(v_stg_rows(i).id, 25) = 0 THEN
                    v_end_dt := TRUNC(GREATEST(v_start_dt + 1, TRUNC(SYSDATE) + MOD(v_stg_rows(i).id, 7)));
                ELSE
                    v_end_dt := TRUNC(ADD_MONTHS(v_start_dt, 12));
                END IF;

                IF v_stg_rows(i).fav_drink IS NULL OR TRIM(v_stg_rows(i).fav_drink) = '' THEN
                    v_drink_clean := 'Water';
                ELSE
                    v_drink_clean := TRIM(v_stg_rows(i).fav_drink);
                END IF;

                v_clean_members.EXTEND;
                v_clean_members(v_clean_members.COUNT).member_id := gp_member_seq.NEXTVAL;
                v_clean_members(v_clean_members.COUNT).source_staging_id := v_stg_rows(i).id;
                v_clean_members(v_clean_members.COUNT).user_id := NULL;
                v_clean_members(v_clean_members.COUNT).tier_id := v_tier_id;
                v_clean_members(v_clean_members.COUNT).trainer_id := NULL;
                v_clean_members(v_clean_members.COUNT).full_name := 'Kigali Member #' || v_stg_rows(i).id;
                v_clean_members(v_clean_members.COUNT).gender := v_gender_clean;
                v_clean_members(v_clean_members.COUNT).birthday := v_bday_trunc;
                v_clean_members(v_clean_members.COUNT).age := v_age_calc;
                v_clean_members(v_clean_members.COUNT).membership_start_date := v_start_dt;
                v_clean_members(v_clean_members.COUNT).membership_end_date := v_end_dt;
                v_clean_members(v_clean_members.COUNT).member_status :=
                    CASE WHEN v_end_dt < TRUNC(SYSDATE) THEN 'EXPIRED' ELSE 'ACTIVE' END;
                v_clean_members(v_clean_members.COUNT).visit_per_week :=
                    LEAST(21, GREATEST(0, NVL(v_stg_rows(i).visit_per_week, 1)));
                v_clean_members(v_clean_members.COUNT).days_per_week :=
                    NVL(TRIM(v_stg_rows(i).days_per_week), 'Mon, Wed, Fri');
                v_clean_members(v_clean_members.COUNT).avg_time_check_in :=
                    NVL(TRIM(v_stg_rows(i).avg_time_check_in), '08:00:00');
                v_clean_members(v_clean_members.COUNT).avg_time_check_out :=
                    NVL(TRIM(v_stg_rows(i).avg_time_check_out), '09:00:00');
                v_clean_members(v_clean_members.COUNT).avg_time_in_gym :=
                    NVL(v_stg_rows(i).avg_time_in_gym, 60);
                v_clean_members(v_clean_members.COUNT).drink_abo :=
                    CASE WHEN UPPER(TRIM(v_stg_rows(i).drink_abo)) IN ('TRUE', 'YES', '1')
                         THEN 'YES' ELSE 'NO' END;
                v_clean_members(v_clean_members.COUNT).fav_drink := v_drink_clean;
                v_clean_members(v_clean_members.COUNT).uses_sauna :=
                    CASE WHEN UPPER(TRIM(v_stg_rows(i).uses_sauna)) IN ('TRUE', 'YES', '1')
                         THEN 'YES' ELSE 'NO' END;
                v_clean_members(v_clean_members.COUNT).created_at := SYSTIMESTAMP;
            END IF;
        END LOOP;
    END LOOP;
    CLOSE c_stg;

    IF v_clean_members.COUNT > 0 THEN
        FORALL j IN 1 .. v_clean_members.COUNT
            INSERT INTO gp_members VALUES v_clean_members(j);
    END IF;

    IF v_rej_rows.COUNT > 0 THEN
        FORALL k IN 1 .. v_rej_rows.COUNT
            INSERT INTO gp_rejected_staging_rows VALUES v_rej_rows(k);
    END IF;

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('=== GYMPULSE LOAD & CLEANING REPORT ===');
    DBMS_OUTPUT.PUT_LINE('Batch ID            : ' || v_batch_id);
    DBMS_OUTPUT.PUT_LINE('Staging Rows Read   : ' || v_total_read);
    DBMS_OUTPUT.PUT_LINE('Clean Loaded        : ' || v_clean_members.COUNT);
    DBMS_OUTPUT.PUT_LINE('Rejected Rows Logged: ' || v_rej_rows.COUNT);
END;
/


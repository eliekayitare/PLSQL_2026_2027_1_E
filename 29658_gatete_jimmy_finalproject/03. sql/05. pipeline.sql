CREATE OR REPLACE PROCEDURE sp_populate_all_from_dataset (
    p_batch_size IN PLS_INTEGER DEFAULT 1000,
    p_actor_user IN VARCHAR2 DEFAULT 'sys_admin_01',
    p_read_cnt   OUT NUMBER,
    p_loaded_cnt OUT NUMBER,
    p_reject_cnt OUT NUMBER
) AS
    CURSOR c_stg IS
        SELECT stg_id,
               ref_area,
               ref_area_label,
               sex,
               comp_breakdown_1,
               comp_breakdown_1_label,
               time_period,
               obs_value
        FROM stg_education_raw;

    TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;
    v_batch t_stg_tab;

    v_region_id     regions.region_id%TYPE;
    v_school_id     schools.school_id%TYPE;
    v_year_id       academic_years.year_id%TYPE;
    v_grade_id      grade_levels.grade_id%TYPE;
    v_max_ratio     grade_levels.max_ratio_target%TYPE;
    v_actor_id      users.user_id%TYPE;

    v_num_val       NUMBER;
    v_yr_num        NUMBER;
    v_yr_label      VARCHAR2(20);
    v_teachers      NUMBER(10,2);
    v_classrooms    NUMBER(10,2);
    v_ratio         NUMBER(8,2);
    v_books_req     NUMBER(12,2);
    v_books_alloc   NUMBER(12,2);
    v_budget_adj    NUMBER(14,2);
    v_reason        VARCHAR2(400);
    v_src_key       VARCHAR2(250);
    v_err_idx       PLS_INTEGER;
    v_batch_loaded  NUMBER;

    TYPE t_enr_rec IS RECORD (
        stg_id            NUMBER,
        source_key        VARCHAR2(250),
        raw_value         VARCHAR2(100),
        school_id         NUMBER,
        grade_id          NUMBER,
        year_id           NUMBER,
        enrolled_students NUMBER(12,2),
        max_ratio_target  NUMBER(6,2)
    );
    TYPE t_enr_tab IS TABLE OF t_enr_rec;
    v_valid_enr t_enr_tab := t_enr_tab();
BEGIN
    p_read_cnt   := 0;
    p_loaded_cnt := 0;
    p_reject_cnt := 0;

    BEGIN
        SELECT user_id INTO v_actor_id FROM users WHERE username = p_actor_user AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            v_actor_id := NULL;
    END;

    -- 1. Ensure all distinct REF_AREA values have a REGION and SCHOOL
    FOR r_area IN (
        SELECT DISTINCT TRIM(ref_area) AS code,
                        NVL(TRIM(ref_area_label), TRIM(ref_area)) AS label_name
        FROM stg_education_raw
        WHERE ref_area IS NOT NULL AND TRIM(ref_area) IS NOT NULL
    ) LOOP
        BEGIN
            SELECT region_id INTO v_region_id FROM regions WHERE region_code = r_area.code AND ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                INSERT INTO regions (region_code, region_name, country_name, is_active)
                VALUES (r_area.code, r_area.label_name, r_area.label_name, 1)
                RETURNING region_id INTO v_region_id;
        END;

        BEGIN
            SELECT school_id INTO v_school_id FROM schools WHERE school_code = 'SCH-' || r_area.code AND ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                INSERT INTO schools (region_id, school_code, school_name, location_type, accreditation_stat, annual_budget)
                VALUES (v_region_id, 'SCH-' || r_area.code, r_area.label_name || ' National System', 'NATIONAL', 'ACTIVE', 50000000)
                RETURNING school_id INTO v_school_id;
        END;
    END LOOP;

    -- 2. Ensure all distinct COMP_BREAKDOWN_1 values exist in GRADE_LEVELS
    FOR r_grd IN (
        SELECT DISTINCT TRIM(comp_breakdown_1) AS g_code,
                        NVL(TRIM(comp_breakdown_1_label), TRIM(comp_breakdown_1)) AS g_name
        FROM stg_education_raw
        WHERE comp_breakdown_1 IS NOT NULL AND TRIM(comp_breakdown_1) IS NOT NULL
    ) LOOP
        BEGIN
            INSERT INTO grade_levels (grade_code, grade_name, max_ratio_target)
            VALUES (r_grd.g_code, r_grd.g_name, 40.00);
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                NULL;
        END;
    END LOOP;

    -- 3. Ensure all distinct TIME_PERIOD years (1970..2024) exist in ACADEMIC_YEARS
    FOR r_yr IN (
        SELECT DISTINCT TO_NUMBER(TRIM(time_period)) AS yr_num
        FROM stg_education_raw
        WHERE REGEXP_LIKE(TRIM(time_period), '^[0-9]{4}$')
    ) LOOP
        v_yr_label := TO_CHAR(r_yr.yr_num) || '-' || TO_CHAR(r_yr.yr_num + 1);
        BEGIN
            INSERT INTO academic_years (year_label, start_date, end_date, is_current)
            VALUES (
                v_yr_label,
                TO_DATE(TO_CHAR(r_yr.yr_num) || '-09-01', 'YYYY-MM-DD'),
                TO_DATE(TO_CHAR(r_yr.yr_num + 1) || '-07-31', 'YYYY-MM-DD'),
                CASE WHEN r_yr.yr_num = 2024 THEN 1 ELSE 0 END
            );
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN
                NULL;
        END;
    END LOOP;

    -- 4. Process staging rows in batches using BULK COLLECT & FORALL SAVE EXCEPTIONS
    OPEN c_stg;
    LOOP
        FETCH c_stg BULK COLLECT INTO v_batch LIMIT p_batch_size;
        EXIT WHEN v_batch.COUNT = 0;

        p_read_cnt := p_read_cnt + v_batch.COUNT;
        v_valid_enr.DELETE;

        FOR i IN 1 .. v_batch.COUNT LOOP
            v_src_key := NVL(TRIM(v_batch(i).ref_area), 'NO_AREA') || '|' ||
                         NVL(TRIM(v_batch(i).comp_breakdown_1), 'NO_LVL') || '|' ||
                         NVL(TRIM(v_batch(i).sex), 'NO_SEX') || '|' ||
                         NVL(TRIM(v_batch(i).time_period), 'NO_YR');
            v_reason  := NULL;
            v_num_val := NULL;

            IF v_batch(i).obs_value IS NULL OR TRIM(v_batch(i).obs_value) IS NULL THEN
                v_reason := 'MISSING_OBS_VALUE';
            ELSE
                BEGIN
                    v_num_val := TO_NUMBER(TRIM(v_batch(i).obs_value));
                    IF v_num_val < 0 THEN
                        v_reason := 'NEGATIVE_ENROLLMENT';
                    END IF;
                EXCEPTION
                    WHEN VALUE_ERROR THEN
                        v_reason := 'NON_NUMERIC_OBS_VALUE';
                END;
            END IF;

            IF v_reason IS NULL THEN
                BEGIN
                    v_yr_num := TO_NUMBER(TRIM(v_batch(i).time_period));
                    IF v_yr_num < 1970 OR v_yr_num > 2024 THEN
                        v_reason := 'YEAR_OUT_OF_RANGE';
                    END IF;
                EXCEPTION
                    WHEN VALUE_ERROR THEN
                        v_reason := 'INVALID_TIME_PERIOD';
                END;
            END IF;

            -- Load Total (_T) rows as canonical school/grade/year enrollment; log Female (F) breakdown separately or if needed
            IF v_reason IS NULL AND NVL(TRIM(v_batch(i).sex), '_T') <> '_T' THEN
                v_reason := 'NON_TOTAL_SEX_BREAKDOWN_SKIPPED';
            END IF;

            IF v_reason IS NOT NULL THEN
                INSERT INTO rejected_rows (stg_id, source_key, raw_value, reject_reason)
                VALUES (v_batch(i).stg_id, v_src_key, v_batch(i).obs_value, v_reason);
                p_reject_cnt := p_reject_cnt + 1;
            ELSE
                SELECT school_id INTO v_school_id
                FROM schools WHERE school_code = 'SCH-' || TRIM(v_batch(i).ref_area) AND ROWNUM = 1;

                SELECT grade_id, max_ratio_target INTO v_grade_id, v_max_ratio
                FROM grade_levels WHERE grade_code = TRIM(v_batch(i).comp_breakdown_1) AND ROWNUM = 1;

                v_yr_label := TO_CHAR(v_yr_num) || '-' || TO_CHAR(v_yr_num + 1);
                SELECT year_id INTO v_year_id
                FROM academic_years WHERE year_label = v_yr_label AND ROWNUM = 1;

                v_valid_enr.EXTEND;
                v_valid_enr(v_valid_enr.COUNT).stg_id            := v_batch(i).stg_id;
                v_valid_enr(v_valid_enr.COUNT).source_key        := v_src_key;
                v_valid_enr(v_valid_enr.COUNT).raw_value         := v_batch(i).obs_value;
                v_valid_enr(v_valid_enr.COUNT).school_id         := v_school_id;
                v_valid_enr(v_valid_enr.COUNT).grade_id          := v_grade_id;
                v_valid_enr(v_valid_enr.COUNT).year_id           := v_year_id;
                v_valid_enr(v_valid_enr.COUNT).enrolled_students := v_num_val;
                v_valid_enr(v_valid_enr.COUNT).max_ratio_target  := v_max_ratio;
            END IF;
        END LOOP;

        v_batch_loaded := 0;
        IF v_valid_enr.COUNT > 0 THEN
            BEGIN
                FORALL j IN 1 .. v_valid_enr.COUNT SAVE EXCEPTIONS
                    INSERT INTO enrollments (
                        school_id, grade_id, year_id,
                        enrolled_students, attendance_rate, dropout_count
                    ) VALUES (
                        v_valid_enr(j).school_id,
                        v_valid_enr(j).grade_id,
                        v_valid_enr(j).year_id,
                        v_valid_enr(j).enrolled_students,
                        90.00,
                        0
                    );
            EXCEPTION
                WHEN OTHERS THEN
                    IF SQLCODE = -24381 THEN
                        FOR e_idx IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                            v_err_idx := SQL%BULK_EXCEPTIONS(e_idx).ERROR_INDEX;
                            INSERT INTO rejected_rows (stg_id, source_key, raw_value, reject_reason)
                            VALUES (
                                v_valid_enr(v_err_idx).stg_id,
                                v_valid_enr(v_err_idx).source_key,
                                v_valid_enr(v_err_idx).raw_value,
                                'DML_ERR_' || SQL%BULK_EXCEPTIONS(e_idx).ERROR_CODE
                            );
                            p_reject_cnt := p_reject_cnt + 1;
                        END LOOP;
                    ELSE
                        RAISE;
                    END IF;
            END;

            v_batch_loaded := v_valid_enr.COUNT - SQL%BULK_EXCEPTIONS.COUNT;
            p_loaded_cnt   := p_loaded_cnt + v_batch_loaded;

            -- 5. Populate TEXTBOOK_ALLOCATIONS & ALERTS_AND_BUDGETS for successfully inserted rows
            FOR j IN 1 .. v_valid_enr.COUNT LOOP
                DECLARE
                    v_was_err BOOLEAN := FALSE;
                BEGIN
                    IF SQL%BULK_EXCEPTIONS.COUNT > 0 THEN
                        FOR e_idx IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                            IF SQL%BULK_EXCEPTIONS(e_idx).ERROR_INDEX = j THEN
                                v_was_err := TRUE;
                                EXIT;
                            END IF;
                        END LOOP;
                    END IF;

                    IF NOT v_was_err THEN
                        v_books_req   := ROUND(v_valid_enr(j).enrolled_students * 1.0, 2);
                        v_books_alloc := ROUND(v_valid_enr(j).enrolled_students * 0.9, 2);

                        INSERT INTO textbook_allocations (
                            school_id, grade_id, year_id,
                            books_requested, books_allocated, allocation_date
                        ) VALUES (
                            v_valid_enr(j).school_id,
                            v_valid_enr(j).grade_id,
                            v_valid_enr(j).year_id,
                            v_books_req,
                            v_books_alloc,
                            SYSDATE
                        );

                        -- Flag high-enrollment records for budget/resource review
                        IF v_valid_enr(j).enrolled_students > 500000 THEN
                            v_budget_adj := ROUND(v_valid_enr(j).enrolled_students * 5, 2);
                            INSERT INTO alerts_and_budgets (
                                school_id, year_id, alert_type, severity_level, message, budget_adjustment
                            ) VALUES (
                                v_valid_enr(j).school_id,
                                v_valid_enr(j).year_id,
                                'HIGH_ENROLLMENT_CAPACITY',
                                'HIGH',
                                'Enrollment ' || TO_CHAR(v_valid_enr(j).enrolled_students) || ' exceeds 500,000 threshold for ' || v_valid_enr(j).source_key,
                                v_budget_adj
                            );
                        END IF;
                    END IF;
                END;
            END LOOP;
        END IF;

        COMMIT;
    END LOOP;
    CLOSE c_stg;

    -- 6. Populate STAFFING_RECORDS per (school_id, year_id) from ENROLLMENTS
    MERGE INTO staffing_records tgt
    USING (
        SELECT e.school_id,
               e.year_id,
               GREATEST(1, ROUND(SUM(e.enrolled_students) / 35, 2)) AS est_teachers,
               GREATEST(1, ROUND(SUM(e.enrolled_students) / 40, 2)) AS est_classrooms,
               ROUND(SUM(e.enrolled_students) / GREATEST(1, ROUND(SUM(e.enrolled_students) / 35, 2)), 2) AS ratio_val
        FROM enrollments e
        GROUP BY e.school_id, e.year_id
    ) src
    ON (tgt.school_id = src.school_id AND tgt.year_id = src.year_id)
    WHEN MATCHED THEN
        UPDATE SET tgt.teacher_count         = src.est_teachers,
                   tgt.classroom_count       = src.est_classrooms,
                   tgt.student_teacher_ratio = src.ratio_val
    WHEN NOT MATCHED THEN
        INSERT (school_id, year_id, teacher_count, classroom_count, student_teacher_ratio)
        VALUES (src.school_id, src.year_id, src.est_teachers, src.est_classrooms, src.ratio_val);

    -- 7. Record batch run in AUDIT_LOG
    INSERT INTO audit_log (actor_user_id, table_name, action_type, record_pk, old_value, new_value)
    VALUES (
        v_actor_id,
        'STG_EDUCATION_RAW',
        'BATCH_PIPELINE_LOAD',
        'READ=' || p_read_cnt,
        'REJECTED=' || p_reject_cnt,
        'LOADED=' || p_loaded_cnt
    );

    COMMIT;
END sp_populate_all_from_dataset;
/
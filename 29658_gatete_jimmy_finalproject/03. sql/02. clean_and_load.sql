CREATE OR REPLACE PROCEDURE sp_clean_load_enrollments (
    p_batch_size IN PLS_INTEGER DEFAULT 5000,
    p_loaded_cnt OUT NUMBER,
    p_reject_cnt OUT NUMBER
) AS
    CURSOR c_stg IS
        SELECT stg_id,
               ref_area,
               comp_breakdown_1,
               time_period,
               obs_value
        FROM stg_education_raw;

    TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;
    v_rows t_stg_tab;

    v_school_id   schools.school_id%TYPE;
    v_year_id     academic_years.year_id%TYPE;
    v_grade_id    grade_levels.grade_id%TYPE;
    v_num_val     NUMBER;
    v_yr_num      NUMBER;
    v_reason      VARCHAR2(400);
    v_is_valid    BOOLEAN;
BEGIN
    p_loaded_cnt := 0;
    p_reject_cnt := 0;

    SELECT school_id INTO v_school_id FROM schools WHERE school_code = 'SCH-NAT-001';
    SELECT year_id INTO v_year_id FROM academic_years WHERE is_current = 1 AND ROWNUM = 1;

    OPEN c_stg;
    LOOP
        FETCH c_stg BULK COLLECT INTO v_rows LIMIT p_batch_size;
        EXIT WHEN v_rows.COUNT = 0;

        FOR i IN 1 .. v_rows.COUNT LOOP
            v_is_valid := TRUE;
            v_reason   := NULL;
            v_num_val  := NULL;
            v_yr_num   := NULL;

            -- Validate enrollment value
            IF v_rows(i).obs_value IS NULL OR TRIM(v_rows(i).obs_value) IS NULL THEN
                v_is_valid := FALSE;
                v_reason   := 'MISSING_OBS_VALUE';
            ELSE
                BEGIN
                    v_num_val := TO_NUMBER(TRIM(v_rows(i).obs_value));
                    IF v_num_val < 0 THEN
                        v_is_valid := FALSE;
                        v_reason   := 'NEGATIVE_ENROLLMENT';
                    END IF;
                EXCEPTION
                    WHEN VALUE_ERROR THEN
                        v_is_valid := FALSE;
                        v_reason   := 'NON_NUMERIC_OBS_VALUE';
                END;
            END IF;

            -- Validate year if present
            IF v_is_valid AND v_rows(i).time_period IS NOT NULL THEN
                BEGIN
                    v_yr_num := TO_NUMBER(TRIM(v_rows(i).time_period));
                    IF v_yr_num < 1970 OR v_yr_num > 2026 THEN
                        v_is_valid := FALSE;
                        v_reason   := 'OUT_OF_RANGE_YEAR';
                    END IF;
                EXCEPTION
                    WHEN VALUE_ERROR THEN
                        v_is_valid := FALSE;
                        v_reason   := 'INVALID_TIME_PERIOD';
                END;
            END IF;

            -- Map education level code to GRADE_LEVELS
            v_grade_id := NULL;
            IF v_is_valid THEN
                BEGIN
                    SELECT grade_id
                    INTO v_grade_id
                    FROM grade_levels
                    WHERE grade_code = TRIM(v_rows(i).comp_breakdown_1)
                      AND ROWNUM = 1;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        SELECT grade_id
                        INTO v_grade_id
                        FROM grade_levels
                        WHERE grade_code = 'ISCED11_1'
                          AND ROWNUM = 1;
                END;
            END IF;

            IF v_is_valid THEN
                BEGIN
                    INSERT INTO enrollments (
                        school_id, grade_id, year_id,
                        enrolled_students, attendance_rate, dropout_count
                    ) VALUES (
                        v_school_id, v_grade_id, v_year_id,
                        v_num_val, 90.00, 0
                    );
                    p_loaded_cnt := p_loaded_cnt + 1;
                EXCEPTION
                    WHEN DUP_VAL_ON_INDEX THEN
                        -- If already inserted for this school/grade/year, aggregate enrollment
                        UPDATE enrollments
                        SET enrolled_students = enrolled_students + v_num_val
                        WHERE school_id = v_school_id
                          AND grade_id  = v_grade_id
                          AND year_id   = v_year_id;
                        p_loaded_cnt := p_loaded_cnt + 1;
                    WHEN OTHERS THEN
                        INSERT INTO rejected_rows (stg_id, source_key, raw_value, reject_reason)
                        VALUES (
                            v_rows(i).stg_id,
                            v_rows(i).ref_area || '|' || v_rows(i).comp_breakdown_1 || '|' || v_rows(i).time_period,
                            v_rows(i).obs_value,
                            'INSERT_ERROR: ' || SUBSTR(SQLERRM, 1, 300)
                        );
                        p_reject_cnt := p_reject_cnt + 1;
                END;
            ELSE
                INSERT INTO rejected_rows (stg_id, source_key, raw_value, reject_reason)
                VALUES (
                    v_rows(i).stg_id,
                    v_rows(i).ref_area || '|' || v_rows(i).comp_breakdown_1 || '|' || v_rows(i).time_period,
                    v_rows(i).obs_value,
                    v_reason
                );
                p_reject_cnt := p_reject_cnt + 1;
            END IF;
        END LOOP;

        COMMIT;
    END LOOP;
    CLOSE c_stg;
END sp_clean_load_enrollments;
/
ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
/

CREATE OR REPLACE PROCEDURE sp_clean_and_load_enrollments (
    p_batch_size IN PLS_INTEGER DEFAULT 1000,
    p_read_cnt   OUT NUMBER,
    p_loaded_cnt OUT NUMBER,
    p_reject_cnt OUT NUMBER
) AS
    CURSOR c_stg IS
        SELECT stg_id,
               ref_area,
               comp_breakdown_1,
               sex,
               time_period,
               obs_value
        FROM stg_education_raw
        ORDER BY stg_id;

    TYPE t_stg_tab IS TABLE OF c_stg%ROWTYPE;
    v_batch t_stg_tab;

    TYPE t_enr_rec IS RECORD (
        stg_id            NUMBER,
        source_key        VARCHAR2(250),
        raw_value         VARCHAR2(100),
        school_id         NUMBER,
        grade_id          NUMBER,
        year_id           NUMBER,
        enrolled_students NUMBER(12,2)
    );
    TYPE t_enr_tab IS TABLE OF t_enr_rec;
    v_valid t_enr_tab := t_enr_tab();

    v_school_id   schools.school_id%TYPE;
    v_grade_id    grade_levels.grade_id%TYPE;
    v_year_id     academic_years.year_id%TYPE;
    v_yr_num      NUMBER;
    v_yr_label    VARCHAR2(20);
    v_num_val     NUMBER;
    v_reason      VARCHAR2(200);
    v_src_key     VARCHAR2(250);
    v_err_idx     PLS_INTEGER;
    v_err_cnt     PLS_INTEGER;
    v_ora_err     NUMBER;
    e_dml_errors  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_dml_errors, -24381);
BEGIN
    p_read_cnt   := 0;
    p_loaded_cnt := 0;
    p_reject_cnt := 0;

    OPEN c_stg;
    LOOP
        FETCH c_stg BULK COLLECT INTO v_batch LIMIT p_batch_size;
        EXIT WHEN v_batch.COUNT = 0;

        p_read_cnt := p_read_cnt + v_batch.COUNT;
        v_valid.DELETE;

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

            IF v_reason IS NULL AND NVL(TRIM(v_batch(i).sex), '_T') <> '_T' THEN
                v_reason := 'NON_TOTAL_SEX_BREAKDOWN';
            END IF;

            IF v_reason IS NULL THEN
                BEGIN
                    SELECT school_id INTO v_school_id
                    FROM schools
                    WHERE school_code = 'SCH-' || TRIM(v_batch(i).ref_area)
                      AND ROWNUM = 1;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        v_reason := 'UNKNOWN_REF_AREA_SCHOOL';
                END;
            END IF;

            IF v_reason IS NULL THEN
                BEGIN
                    SELECT grade_id INTO v_grade_id
                    FROM grade_levels
                    WHERE grade_code = TRIM(v_batch(i).comp_breakdown_1)
                      AND ROWNUM = 1;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        v_reason := 'UNKNOWN_GRADE_LEVEL';
                END;
            END IF;

            IF v_reason IS NULL THEN
                v_yr_label := TO_CHAR(v_yr_num) || '-' || TO_CHAR(v_yr_num + 1);
                BEGIN
                    SELECT year_id INTO v_year_id
                    FROM academic_years
                    WHERE year_label = v_yr_label
                      AND ROWNUM = 1;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        v_reason := 'UNKNOWN_ACADEMIC_YEAR';
                END;
            END IF;

            IF v_reason IS NOT NULL THEN
                INSERT INTO rejected_rows (stg_id, source_key, raw_value, reject_reason)
                VALUES (v_batch(i).stg_id, v_src_key, v_batch(i).obs_value, v_reason);
                p_reject_cnt := p_reject_cnt + 1;
            ELSE
                v_valid.EXTEND;
                v_valid(v_valid.COUNT).stg_id            := v_batch(i).stg_id;
                v_valid(v_valid.COUNT).source_key        := v_src_key;
                v_valid(v_valid.COUNT).raw_value         := v_batch(i).obs_value;
                v_valid(v_valid.COUNT).school_id         := v_school_id;
                v_valid(v_valid.COUNT).grade_id          := v_grade_id;
                v_valid(v_valid.COUNT).year_id           := v_year_id;
                v_valid(v_valid.COUNT).enrolled_students := v_num_val;
            END IF;
        END LOOP;

        IF v_valid.COUNT > 0 THEN
            BEGIN
                FORALL j IN 1 .. v_valid.COUNT SAVE EXCEPTIONS
                    INSERT INTO enrollments (
                        school_id, grade_id, year_id,
                        enrolled_students, attendance_rate, dropout_count
                    ) VALUES (
                        v_valid(j).school_id,
                        v_valid(j).grade_id,
                        v_valid(j).year_id,
                        v_valid(j).enrolled_students,
                        90.00,
                        0
                    );
                v_err_cnt := 0;
            EXCEPTION
                WHEN e_dml_errors THEN
                    v_err_cnt := SQL%BULK_EXCEPTIONS.COUNT;
                    FOR e_idx IN 1 .. v_err_cnt LOOP
                        v_err_idx := SQL%BULK_EXCEPTIONS(e_idx).ERROR_INDEX;
                        v_ora_err := SQL%BULK_EXCEPTIONS(e_idx).ERROR_CODE;
                        INSERT INTO rejected_rows (stg_id, source_key, raw_value, reject_reason)
                        VALUES (
                            v_valid(v_err_idx).stg_id,
                            v_valid(v_err_idx).source_key,
                            v_valid(v_err_idx).raw_value,
                            'DML_ERR_' || TO_CHAR(v_ora_err)
                        );
                        p_reject_cnt := p_reject_cnt + 1;
                    END LOOP;
            END;

            p_loaded_cnt := p_loaded_cnt + (v_valid.COUNT - v_err_cnt);
        END IF;

        COMMIT;
    END LOOP;
    CLOSE c_stg;
END sp_clean_and_load_enrollments;
/
ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_read   NUMBER;
    v_loaded NUMBER;
    v_reject NUMBER;
BEGIN
    DELETE FROM enrollments;
    DELETE FROM rejected_rows;
    COMMIT;

    sp_clean_and_load_enrollments(1000, v_read, v_loaded, v_reject);
    DBMS_OUTPUT.PUT_LINE('Read: ' || v_read || ' | Loaded: ' || v_loaded || ' | Rejected: ' || v_reject);
END;
/

SELECT reject_reason, COUNT(*) AS cnt
FROM rejected_rows
GROUP BY reject_reason
ORDER BY cnt DESC;
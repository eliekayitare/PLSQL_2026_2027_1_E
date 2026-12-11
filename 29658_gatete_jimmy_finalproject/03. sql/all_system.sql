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



ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
/

-- 1. Seed sample active & inactive users if not already present
DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_cnt FROM users WHERE username = 'admin_sys';
    IF v_cnt = 0 THEN
        INSERT INTO users (username, full_name, role_name, is_active)
        VALUES ('admin_sys', 'System Administrator', 'SYS_ADMIN', 1);
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM users WHERE username = 'inspector_1';
    IF v_cnt = 0 THEN
        INSERT INTO users (username, full_name, role_name, is_active)
        VALUES ('inspector_1', 'District Inspector', 'DISTRICT_INSPECTOR', 1);
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM users WHERE username = 'inactive_user';
    IF v_cnt = 0 THEN
        INSERT INTO users (username, full_name, role_name, is_active)
        VALUES ('inactive_user', 'Disabled Account', 'SCHOOL_ADMIN', 0);
    END IF;

    COMMIT;
END;
/

-- 2. Package spec: Role check, audit logging, and business-rule operations
CREATE OR REPLACE PACKAGE pkg_edu_system AS
    e_inactive_user  EXCEPTION;
    e_unauthorized   EXCEPTION;
    e_business_rule  EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_inactive_user, -20001);
    PRAGMA EXCEPTION_INIT(e_unauthorized,  -20002);
    PRAGMA EXCEPTION_INIT(e_business_rule, -20003);

    PROCEDURE assert_role (
        p_user_id       IN NUMBER,
        p_allowed_roles IN VARCHAR2 -- comma-separated, e.g. 'SYS_ADMIN,DISTRICT_INSPECTOR'
    );

    PROCEDURE log_audit (
        p_user_id     IN NUMBER,
        p_table_name  IN VARCHAR2,
        p_record_id   IN NUMBER,
        p_action_type IN VARCHAR2,
        p_old_value   IN VARCHAR2,
        p_new_value   IN VARCHAR2
    );

    PROCEDURE record_enrollment (
        p_user_id           IN NUMBER,
        p_school_id         IN NUMBER,
        p_grade_id          IN NUMBER,
        p_year_id           IN NUMBER,
        p_enrolled_students IN NUMBER,
        p_teacher_count     IN NUMBER DEFAULT 25,
        p_attendance_rate   IN NUMBER DEFAULT 92.00,
        p_dropout_count     IN NUMBER DEFAULT 0
    );

    PROCEDURE allocate_textbooks (
        p_user_id         IN NUMBER,
        p_school_id       IN NUMBER,
        p_grade_id        IN NUMBER,
        p_year_id         IN NUMBER,
        p_subject_name    IN VARCHAR2,
        p_required_qty    IN NUMBER,
        p_distributed_qty IN NUMBER
    );
END pkg_edu_system;
/

CREATE OR REPLACE PACKAGE BODY pkg_edu_system AS

    PROCEDURE assert_role (
        p_user_id       IN NUMBER,
        p_allowed_roles IN VARCHAR2
    ) AS
        v_role      users.role_name%TYPE;
        v_is_active users.is_active%TYPE;
        v_roles_csv VARCHAR2(4000) := ',' || REPLACE(UPPER(p_allowed_roles), ' ', '') || ',';
    BEGIN
        IF p_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20002, 'Access denied: user_id is required.');
        END IF;

        BEGIN
            SELECT UPPER(role_name), NVL(is_active, 0)
            INTO v_role, v_is_active
            FROM users
            WHERE user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20002, 'Access denied: user ID ' || p_user_id || ' does not exist.');
        END;

        IF v_is_active <> 1 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access blocked: user account ' || p_user_id || ' is inactive.');
        END IF;

        IF INSTR(v_roles_csv, ',' || v_role || ',') = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Access denied: role ' || v_role || ' is not allowed for this action (required: ' || p_allowed_roles || ').'
            );
        END IF;
    END assert_role;

    PROCEDURE log_audit (
        p_user_id     IN NUMBER,
        p_table_name  IN VARCHAR2,
        p_record_id   IN NUMBER,
        p_action_type IN VARCHAR2,
        p_old_value   IN VARCHAR2,
        p_new_value   IN VARCHAR2
    ) AS
    BEGIN
        INSERT INTO audit_log (
            user_id, table_name, record_id, action_type, old_value, new_value, changed_at
        ) VALUES (
            p_user_id, p_table_name, p_record_id, p_action_type,
            SUBSTR(p_old_value, 1, 1000), SUBSTR(p_new_value, 1, 1000), SYSTIMESTAMP
        );
    END log_audit;

    PROCEDURE record_enrollment (
        p_user_id           IN NUMBER,
        p_school_id         IN NUMBER,
        p_grade_id          IN NUMBER,
        p_year_id           IN NUMBER,
        p_enrolled_students IN NUMBER,
        p_teacher_count     IN NUMBER DEFAULT 25,
        p_attendance_rate   IN NUMBER DEFAULT 92.00,
        p_dropout_count     IN NUMBER DEFAULT 0
    ) AS
        v_enr_id NUMBER;
    BEGIN
        assert_role(p_user_id, 'SYS_ADMIN,DISTRICT_INSPECTOR,SCHOOL_ADMIN');

        IF p_enrolled_students IS NULL OR p_enrolled_students < 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: enrolled_students cannot be negative or null.');
        END IF;

        IF p_teacher_count IS NULL OR p_teacher_count <= 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: teacher_count must be greater than zero.');
        END IF;

        IF p_attendance_rate < 0 OR p_attendance_rate > 100 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: attendance_rate must be between 0 and 100.');
        END IF;

        IF p_dropout_count < 0 OR p_dropout_count > p_enrolled_students THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: dropout_count must be between 0 and enrolled_students.');
        END IF;

        INSERT INTO enrollments (
            school_id, grade_id, year_id, enrolled_students,
            teacher_count, attendance_rate, dropout_count
        ) VALUES (
            p_school_id, p_grade_id, p_year_id, p_enrolled_students,
            p_teacher_count, p_attendance_rate, p_dropout_count
        )
        RETURNING enrollment_id INTO v_enr_id;

        log_audit(
            p_user_id     => p_user_id,
            p_table_name  => 'ENROLLMENTS',
            p_record_id   => v_enr_id,
            p_action_type => 'INSERT',
            p_old_value   => NULL,
            p_new_value   => 'school_id=' || p_school_id || ',enrolled=' || p_enrolled_students || ',teachers=' || p_teacher_count
        );
    END record_enrollment;

    PROCEDURE allocate_textbooks (
        p_user_id         IN NUMBER,
        p_school_id       IN NUMBER,
        p_grade_id        IN NUMBER,
        p_year_id         IN NUMBER,
        p_subject_name    IN VARCHAR2,
        p_required_qty    IN NUMBER,
        p_distributed_qty IN NUMBER
    ) AS
        v_alloc_id NUMBER;
    BEGIN
        assert_role(p_user_id, 'SYS_ADMIN,DISTRICT_INSPECTOR');

        IF p_required_qty IS NULL OR p_required_qty <= 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: required_qty must be positive.');
        END IF;

        IF p_distributed_qty IS NULL OR p_distributed_qty < 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: distributed_qty cannot be negative.');
        END IF;

        IF p_distributed_qty > p_required_qty THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: distributed_qty cannot exceed required_qty.');
        END IF;

        INSERT INTO textbook_allocations (
            school_id, grade_id, year_id, subject_name, required_qty, distributed_qty
        ) VALUES (
            p_school_id, p_grade_id, p_year_id, p_subject_name, p_required_qty, p_distributed_qty
        )
        RETURNING allocation_id INTO v_alloc_id;

        log_audit(
            p_user_id     => p_user_id,
            p_table_name  => 'TEXTBOOK_ALLOCATIONS',
            p_record_id   => v_alloc_id,
            p_action_type => 'INSERT',
            p_old_value   => NULL,
            p_new_value   => 'school_id=' || p_school_id || ',subject=' || p_subject_name || ',req=' || p_required_qty || ',dist=' || p_distributed_qty
        );
    END allocate_textbooks;

END pkg_edu_system;
/

-- 3. Trigger 1: Calculate student_teacher_ratio & overcrowding flag + raise alert when high
CREATE OR REPLACE TRIGGER trg_enr_calc_ratios_alert
BEFORE INSERT OR UPDATE OF enrolled_students, teacher_count ON enrollments
FOR EACH ROW
DECLARE
    v_teachers NUMBER;
    v_ratio    NUMBER(8,2);
    v_crowd    VARCHAR2(1);
BEGIN
    v_teachers := CASE WHEN NVL(:NEW.teacher_count, 0) <= 0 THEN 25 ELSE :NEW.teacher_count END;
    :NEW.teacher_count := v_teachers;

    v_ratio := ROUND(NVL(:NEW.enrolled_students, 0) / v_teachers, 2);
    v_crowd := CASE WHEN v_ratio > 40 OR NVL(:NEW.enrolled_students, 0) > 1000 THEN 'Y' ELSE 'N' END;

    :NEW.student_teacher_ratio := v_ratio;
    :NEW.overcrowded_flag      := v_crowd;

    IF v_crowd = 'Y' THEN
        INSERT INTO alerts_and_budgets (
            school_id, year_id, alert_type, severity, alert_message, status
        ) VALUES (
            :NEW.school_id,
            :NEW.year_id,
            'OVERCROWDING',
            'HIGH',
            'Enrollment=' || :NEW.enrolled_students || ', ratio=' || v_ratio || ' exceeds threshold.',
            'OPEN'
        );
    END IF;
END;
/

-- 4. Trigger 2: Compute textbook shortage & log alert when shortage > 0
CREATE OR REPLACE TRIGGER trg_textbook_calc_gap_alert
BEFORE INSERT OR UPDATE OF required_qty, distributed_qty ON textbook_allocations
FOR EACH ROW
DECLARE
    v_shortage NUMBER;
BEGIN
    v_shortage := GREATEST(NVL(:NEW.required_qty, 0) - NVL(:NEW.distributed_qty, 0), 0);
    :NEW.shortage_qty := v_shortage;

    IF v_shortage > 0 THEN
        INSERT INTO alerts_and_budgets (
            school_id, year_id, alert_type, severity, alert_message, status
        ) VALUES (
            :NEW.school_id,
            :NEW.year_id,
            'TEXTBOOK_SHORTAGE',
            'MEDIUM',
            NVL(:NEW.subject_name, 'General') || ' shortage of ' || v_shortage || ' textbooks.',
            'OPEN'
        );
    END IF;
END;
/

-- 5. Trigger 3: Prevent reducing school annual_budget below 10,000 and audit changes
CREATE OR REPLACE TRIGGER trg_school_budget_guard
BEFORE UPDATE OF annual_budget ON schools
FOR EACH ROW
BEGIN
    IF :NEW.annual_budget < 10000 THEN
        RAISE_APPLICATION_ERROR(-20010, 'Automatic rule blocked: school annual_budget cannot be below 10,000.');
    END IF;
END;
/

-- 6. Trigger 4: Block staffing rows for inactive schools
CREATE OR REPLACE TRIGGER trg_staff_active_guard
BEFORE INSERT OR UPDATE OF school_id ON staffing_records
FOR EACH ROW
DECLARE
    v_stat schools.accreditation_stat%TYPE;
BEGIN
    SELECT UPPER(NVL(accreditation_stat, 'ACTIVE'))
    INTO v_stat
    FROM schools
    WHERE school_id = :NEW.school_id;

    IF v_stat <> 'ACTIVE' THEN
        RAISE_APPLICATION_ERROR(-20011, 'Automatic rule blocked: cannot assign staff to non-ACTIVE school ' || :NEW.school_id);
    END IF;
END;
/


ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;

SELECT table_name, column_name, data_type
FROM user_tab_columns
WHERE table_name IN (
    'USERS',
    'SCHOOLS',
    'ENROLLMENTS',
    'TEXTBOOK_ALLOCATIONS',
    'ALERTS_AND_BUDGETS',
    'AUDIT_LOG',
    'STAFFING_RECORDS'
)
ORDER BY table_name, column_id;

SELECT table_name, column_name, data_type
FROM user_tab_columns
WHERE table_name IN ('ENROLLMENTS', 'ALERTS_AND_BUDGETS', 'SCHOOLS')
ORDER BY table_name, column_id;



ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
/

-- 1. Seed sample active & inactive users if not already present
DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_cnt FROM users WHERE username = 'admin_sys';
    IF v_cnt = 0 THEN
        INSERT INTO users (username, full_name, role_name, is_active)
        VALUES ('admin_sys', 'System Administrator', 'SYS_ADMIN', 1);
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM users WHERE username = 'inspector_1';
    IF v_cnt = 0 THEN
        INSERT INTO users (username, full_name, role_name, is_active)
        VALUES ('inspector_1', 'District Inspector', 'DISTRICT_INSPECTOR', 1);
    END IF;

    SELECT COUNT(*) INTO v_cnt FROM users WHERE username = 'inactive_user';
    IF v_cnt = 0 THEN
        INSERT INTO users (username, full_name, role_name, is_active)
        VALUES ('inactive_user', 'Disabled Account', 'SCHOOL_ADMIN', 0);
    END IF;

    COMMIT;
END;
/


-- 2. Package spec
CREATE OR REPLACE PACKAGE pkg_edu_system AS
    e_inactive_user EXCEPTION;
    e_unauthorized  EXCEPTION;
    e_business_rule EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_inactive_user, -20001);
    PRAGMA EXCEPTION_INIT(e_unauthorized,  -20002);
    PRAGMA EXCEPTION_INIT(e_business_rule, -20003);

    PROCEDURE assert_role (
        p_user_id       IN NUMBER,
        p_allowed_roles IN VARCHAR2
    );

    PROCEDURE log_audit (
        p_actor_user_id IN NUMBER,
        p_table_name    IN VARCHAR2,
        p_record_pk     IN VARCHAR2,
        p_action_type   IN VARCHAR2,
        p_old_value     IN VARCHAR2,
        p_new_value     IN VARCHAR2
    );

    PROCEDURE record_enrollment (
        p_user_id           IN NUMBER,
        p_school_id         IN NUMBER,
        p_grade_id          IN NUMBER,
        p_year_id           IN NUMBER,
        p_enrolled_students IN NUMBER,
        p_attendance_rate   IN NUMBER DEFAULT 92.00,
        p_dropout_count     IN NUMBER DEFAULT 0
    );

    PROCEDURE allocate_textbooks (
        p_user_id          IN NUMBER,
        p_school_id        IN NUMBER,
        p_grade_id         IN NUMBER,
        p_year_id          IN NUMBER,
        p_books_requested  IN NUMBER,
        p_books_allocated  IN NUMBER,
        p_allocation_date  IN DATE DEFAULT SYSDATE
    );
END pkg_edu_system;
/



-- 3. Package body
CREATE OR REPLACE PACKAGE BODY pkg_edu_system AS

    PROCEDURE assert_role (
        p_user_id       IN NUMBER,
        p_allowed_roles IN VARCHAR2
    ) AS
        v_role      users.role_name%TYPE;
        v_is_active users.is_active%TYPE;
        v_roles_csv VARCHAR2(4000) := ',' || REPLACE(UPPER(p_allowed_roles), ' ', '') || ',';
    BEGIN
        IF p_user_id IS NULL THEN
            RAISE_APPLICATION_ERROR(-20002, 'Access denied: user_id is required.');
        END IF;

        BEGIN
            SELECT UPPER(role_name), NVL(is_active, 0)
            INTO v_role, v_is_active
            FROM users
            WHERE user_id = p_user_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20002, 'Access denied: user ID ' || p_user_id || ' does not exist.');
        END;

        IF v_is_active <> 1 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Access blocked: user account ' || p_user_id || ' is inactive.');
        END IF;

        IF INSTR(v_roles_csv, ',' || v_role || ',') = 0 THEN
            RAISE_APPLICATION_ERROR(
                -20002,
                'Access denied: role ' || v_role || ' is not allowed (required: ' || p_allowed_roles || ').'
            );
        END IF;
    END assert_role;

    PROCEDURE log_audit (
        p_actor_user_id IN NUMBER,
        p_table_name    IN VARCHAR2,
        p_record_pk     IN VARCHAR2,
        p_action_type   IN VARCHAR2,
        p_old_value     IN VARCHAR2,
        p_new_value     IN VARCHAR2
    ) AS
    BEGIN
        INSERT INTO audit_log (
            actor_user_id, table_name, action_type, record_pk, old_value, new_value, changed_at
        ) VALUES (
            p_actor_user_id, p_table_name, p_action_type, TO_CHAR(p_record_pk),
            SUBSTR(p_old_value, 1, 1000), SUBSTR(p_new_value, 1, 1000), SYSTIMESTAMP
        );
    END log_audit;

    PROCEDURE record_enrollment (
        p_user_id           IN NUMBER,
        p_school_id         IN NUMBER,
        p_grade_id          IN NUMBER,
        p_year_id           IN NUMBER,
        p_enrolled_students IN NUMBER,
        p_attendance_rate   IN NUMBER DEFAULT 92.00,
        p_dropout_count     IN NUMBER DEFAULT 0
    ) AS
        v_enr_id NUMBER;
    BEGIN
        assert_role(p_user_id, 'SYS_ADMIN,DISTRICT_INSPECTOR,SCHOOL_ADMIN');

        IF p_enrolled_students IS NULL OR p_enrolled_students < 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: enrolled_students must be >= 0.');
        END IF;

        IF p_attendance_rate < 0 OR p_attendance_rate > 100 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: attendance_rate must be between 0 and 100.');
        END IF;

        IF p_dropout_count < 0 OR p_dropout_count > p_enrolled_students THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: dropout_count must be between 0 and enrolled_students.');
        END IF;

        INSERT INTO enrollments (
            school_id, grade_id, year_id, enrolled_students, attendance_rate, dropout_count
        ) VALUES (
            p_school_id, p_grade_id, p_year_id, p_enrolled_students, p_attendance_rate, p_dropout_count
        )
        RETURNING enrollment_id INTO v_enr_id;

        log_audit(
            p_actor_user_id => p_user_id,
            p_table_name    => 'ENROLLMENTS',
            p_record_pk     => TO_CHAR(v_enr_id),
            p_action_type   => 'INSERT',
            p_old_value     => NULL,
            p_new_value     => 'school_id=' || p_school_id || ',enrolled=' || p_enrolled_students || ',attendance=' || p_attendance_rate
        );
    END record_enrollment;

    PROCEDURE allocate_textbooks (
        p_user_id          IN NUMBER,
        p_school_id        IN NUMBER,
        p_grade_id         IN NUMBER,
        p_year_id          IN NUMBER,
        p_books_requested  IN NUMBER,
        p_books_allocated  IN NUMBER,
        p_allocation_date  IN DATE DEFAULT SYSDATE
    ) AS
        v_alloc_id NUMBER;
    BEGIN
        assert_role(p_user_id, 'SYS_ADMIN,DISTRICT_INSPECTOR');

        IF p_books_requested IS NULL OR p_books_requested <= 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: books_requested must be > 0.');
        END IF;

        IF p_books_allocated IS NULL OR p_books_allocated < 0 THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: books_allocated must be >= 0.');
        END IF;

        IF p_books_allocated > p_books_requested THEN
            RAISE_APPLICATION_ERROR(-20003, 'Business rule failed: books_allocated cannot exceed books_requested.');
        END IF;

        INSERT INTO textbook_allocations (
            school_id, grade_id, year_id, books_requested, books_allocated, allocation_date
        ) VALUES (
            p_school_id, p_grade_id, p_year_id, p_books_requested, p_books_allocated, p_allocation_date
        )
        RETURNING allocation_id INTO v_alloc_id;

        log_audit(
            p_actor_user_id => p_user_id,
            p_table_name    => 'TEXTBOOK_ALLOCATIONS',
            p_record_pk     => TO_CHAR(v_alloc_id),
            p_action_type   => 'INSERT',
            p_old_value     => NULL,
            p_new_value     => 'school_id=' || p_school_id || ',req=' || p_books_requested || ',alloc=' || p_books_allocated
        );
    END allocate_textbooks;

END pkg_edu_system;
/


-- 4. Trigger 1: High-enrollment alert on ENROLLMENTS
CREATE OR REPLACE TRIGGER trg_enr_high_enrollment_alert
AFTER INSERT OR UPDATE OF enrolled_students ON enrollments
FOR EACH ROW
WHEN (NVL(NEW.enrolled_students, 0) > 1000)
BEGIN
    INSERT INTO alerts_and_budgets (
        school_id, year_id, alert_type, severity_level, message, budget_adjustment, created_at
    ) VALUES (
        :NEW.school_id,
        :NEW.year_id,
        'HIGH_ENROLLMENT',
        'HIGH',
        'Enrollment of ' || :NEW.enrolled_students || ' exceeds 1,000 threshold.',
        ROUND(NVL(:NEW.enrolled_students, 0) * 15, 2),
        SYSTIMESTAMP
    );
END;
/

-- 5. Trigger 2: Textbook shortfall alert on TEXTBOOK_ALLOCATIONS
CREATE OR REPLACE TRIGGER trg_textbook_shortfall_alert
AFTER INSERT OR UPDATE OF books_requested, books_allocated ON textbook_allocations
FOR EACH ROW
WHEN (NVL(NEW.books_requested, 0) > NVL(NEW.books_allocated, 0))
DECLARE
    v_gap NUMBER := NVL(:NEW.books_requested, 0) - NVL(:NEW.books_allocated, 0);
BEGIN
    INSERT INTO alerts_and_budgets (
        school_id, year_id, alert_type, severity_level, message, budget_adjustment, created_at
    ) VALUES (
        :NEW.school_id,
        :NEW.year_id,
        'BOOK_SHORTFALL',
        'MEDIUM',
        'Shortfall of ' || v_gap || ' textbooks (requested ' || :NEW.books_requested || ', allocated ' || :NEW.books_allocated || ').',
        ROUND(v_gap * 12, 2),
        SYSTIMESTAMP
    );
END;
/


ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_admin_id    NUMBER;
    v_inactive_id NUMBER;
    v_school_id   NUMBER;
    v_grade_id    NUMBER;
    v_year_id     NUMBER;
BEGIN
    -- Ensure active & inactive test users exist
    BEGIN
        SELECT user_id INTO v_admin_id
        FROM users
        WHERE UPPER(username) = 'ADMIN_SYS' AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT INTO users (username, full_name, role_name, is_active)
            VALUES ('admin_sys', 'System Administrator', 'SYS_ADMIN', 1)
            RETURNING user_id INTO v_admin_id;
    END;

    BEGIN
        SELECT user_id INTO v_inactive_id
        FROM users
        WHERE UPPER(username) = 'INACTIVE_USER' AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT INTO users (username, full_name, role_name, is_active)
            VALUES ('inactive_user', 'Disabled Account', 'SCHOOL_ADMIN', 0)
            RETURNING user_id INTO v_inactive_id;
    END;

    -- Grab first available reference IDs
    SELECT school_id INTO v_school_id FROM schools WHERE ROWNUM = 1;
    SELECT grade_id  INTO v_grade_id  FROM grade_levels WHERE ROWNUM = 1;
    SELECT year_id   INTO v_year_id   FROM academic_years WHERE ROWNUM = 1;

    -- 1. Valid enrollment (> 1000 triggers HIGH_ENROLLMENT alert + logs AUDIT_LOG)
    pkg_edu_system.record_enrollment(
        p_user_id           => v_admin_id,
        p_school_id         => v_school_id,
        p_grade_id          => v_grade_id,
        p_year_id           => v_year_id,
        p_enrolled_students => 1500,
        p_attendance_rate   => 94.5,
        p_dropout_count     => 10
    );
    DBMS_OUTPUT.PUT_LINE('PASS 1: Valid enrollment recorded.');

    -- 2. Valid textbook allocation with shortfall (triggers BOOK_SHORTFALL alert + logs AUDIT_LOG)
    pkg_edu_system.allocate_textbooks(
        p_user_id         => v_admin_id,
        p_school_id       => v_school_id,
        p_grade_id        => v_grade_id,
        p_year_id         => v_year_id,
        p_books_requested => 500,
        p_books_allocated => 320
    );
    DBMS_OUTPUT.PUT_LINE('PASS 2: Textbook allocation recorded.');

    -- 3. Inactive user should be blocked (-20001)
    BEGIN
        pkg_edu_system.record_enrollment(
            p_user_id           => v_inactive_id,
            p_school_id         => v_school_id,
            p_grade_id          => v_grade_id,
            p_year_id           => v_year_id,
            p_enrolled_students => 200
        );
        DBMS_OUTPUT.PUT_LINE('FAIL 3: Inactive user was not blocked.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('PASS 3: Inactive user blocked -> ' || SQLERRM);
    END;

    -- 4. Negative enrollment should be blocked (-20003)
    BEGIN
        pkg_edu_system.record_enrollment(
            p_user_id           => v_admin_id,
            p_school_id         => v_school_id,
            p_grade_id          => v_grade_id,
            p_year_id           => v_year_id,
            p_enrolled_students => -50
        );
        DBMS_OUTPUT.PUT_LINE('FAIL 4: Negative enrollment was not blocked.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('PASS 4: Negative enrollment blocked -> ' || SQLERRM);
    END;

    COMMIT;
END;
/

SELECT audit_id, actor_user_id, table_name, action_type, record_pk, new_value, changed_at
FROM audit_log
ORDER BY audit_id DESC
FETCH FIRST 5 ROWS ONLY;

SELECT alert_id, school_id, year_id, alert_type, severity_level, message, budget_adjustment
FROM alerts_and_budgets
ORDER BY alert_id DESC
FETCH FIRST 5 ROWS ONLY;

-- 6. Trigger 3: Prevent negative budget_adjustment in ALERTS_AND_BUDGETS
CREATE OR REPLACE TRIGGER trg_alert_budget_adj_check
BEFORE INSERT OR UPDATE OF budget_adjustment ON alerts_and_budgets
FOR EACH ROW
BEGIN
    IF NVL(:NEW.budget_adjustment, 0) < 0 THEN
        RAISE_APPLICATION_ERROR(-20010, 'Automatic rule blocked: budget_adjustment cannot be negative.');
    END IF;
END;
/

ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
SET SERVEROUTPUT ON SIZE UNLIMITED;

DECLARE
    v_admin_id    NUMBER;
    v_inactive_id NUMBER;
    v_school_id   NUMBER;
    v_grade_id    NUMBER;
    v_year_id     NUMBER;
    v_region_id   NUMBER;
    v_has_start   NUMBER;
    v_has_end     NUMBER;
    v_sql         VARCHAR2(1000);
BEGIN
    -- Ensure active & inactive test users exist
    BEGIN
        SELECT user_id INTO v_admin_id
        FROM users
        WHERE UPPER(username) = 'ADMIN_SYS' AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT INTO users (username, full_name, role_name, is_active)
            VALUES ('admin_sys', 'System Administrator', 'SYS_ADMIN', 1)
            RETURNING user_id INTO v_admin_id;
    END;

    BEGIN
        SELECT user_id INTO v_inactive_id
        FROM users
        WHERE UPPER(username) = 'INACTIVE_USER' AND ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT INTO users (username, full_name, role_name, is_active)
            VALUES ('inactive_user', 'Disabled Account', 'SCHOOL_ADMIN', 0)
            RETURNING user_id INTO v_inactive_id;
    END;

    -- Fetch or create a fallback school if needed
    BEGIN
        SELECT school_id INTO v_school_id FROM schools WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            BEGIN
                SELECT region_id INTO v_region_id FROM regions WHERE ROWNUM = 1;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    INSERT INTO regions (region_code, region_name)
                    VALUES ('REG-01', 'Default Region')
                    RETURNING region_id INTO v_region_id;
            END;

            INSERT INTO schools (region_id, school_code, school_name)
            VALUES (v_region_id, 'SCH-TEST', 'Test National School')
            RETURNING school_id INTO v_school_id;
    END;

    -- Fetch or create a fallback grade_level if needed
    BEGIN
        SELECT grade_id INTO v_grade_id FROM grade_levels WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            INSERT INTO grade_levels (grade_code, grade_name)
            VALUES ('GRD-TEST', 'Secondary Total')
            RETURNING grade_id INTO v_grade_id;
    END;

    -- Fetch or create a fallback academic_year dynamically based on existing columns
    BEGIN
        SELECT year_id INTO v_year_id FROM academic_years WHERE ROWNUM = 1;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            SELECT COUNT(*) INTO v_has_start
            FROM all_tab_columns
            WHERE owner = 'EDUCATION' AND table_name = 'ACADEMIC_YEARS' AND column_name = 'START_YEAR';

            SELECT COUNT(*) INTO v_has_end
            FROM all_tab_columns
            WHERE owner = 'EDUCATION' AND table_name = 'ACADEMIC_YEARS' AND column_name = 'END_YEAR';

            IF v_has_start > 0 AND v_has_end > 0 THEN
                v_sql := 'INSERT INTO academic_years (year_label, start_year, end_year) VALUES (:1, :2, :3) RETURNING year_id INTO :4';
                EXECUTE IMMEDIATE v_sql USING '2023-2024', 2023, 2024, OUT v_year_id;
            ELSIF v_has_start > 0 THEN
                v_sql := 'INSERT INTO academic_years (year_label, start_year) VALUES (:1, :2) RETURNING year_id INTO :3';
                EXECUTE IMMEDIATE v_sql USING '2023-2024', 2023, OUT v_year_id;
            ELSE
                v_sql := 'INSERT INTO academic_years (year_label) VALUES (:1) RETURNING year_id INTO :2';
                EXECUTE IMMEDIATE v_sql USING '2023-2024', OUT v_year_id;
            END IF;
    END;

    -- 1. Valid enrollment (> 1000 triggers HIGH_ENROLLMENT alert + logs AUDIT_LOG)
    pkg_edu_system.record_enrollment(
        p_user_id           => v_admin_id,
        p_school_id         => v_school_id,
        p_grade_id          => v_grade_id,
        p_year_id           => v_year_id,
        p_enrolled_students => 1500,
        p_attendance_rate   => 94.5,
        p_dropout_count     => 10
    );
    DBMS_OUTPUT.PUT_LINE('PASS 1: Valid enrollment recorded.');

    -- 2. Valid textbook allocation with shortfall (triggers BOOK_SHORTFALL alert + logs AUDIT_LOG)
    pkg_edu_system.allocate_textbooks(
        p_user_id         => v_admin_id,
        p_school_id       => v_school_id,
        p_grade_id        => v_grade_id,
        p_year_id         => v_year_id,
        p_books_requested => 500,
        p_books_allocated => 320
    );
    DBMS_OUTPUT.PUT_LINE('PASS 2: Textbook allocation recorded.');

    -- 3. Inactive user should be blocked (-20001)
    BEGIN
        pkg_edu_system.record_enrollment(
            p_user_id           => v_inactive_id,
            p_school_id         => v_school_id,
            p_grade_id          => v_grade_id,
            p_year_id           => v_year_id,
            p_enrolled_students => 200
        );
        DBMS_OUTPUT.PUT_LINE('FAIL 3: Inactive user was not blocked.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('PASS 3: Inactive user blocked -> ' || SQLERRM);
    END;

    -- 4. Negative enrollment should be blocked (-20003)
    BEGIN
        pkg_edu_system.record_enrollment(
            p_user_id           => v_admin_id,
            p_school_id         => v_school_id,
            p_grade_id          => v_grade_id,
            p_year_id           => v_year_id,
            p_enrolled_students => -50
        );
        DBMS_OUTPUT.PUT_LINE('FAIL 4: Negative enrollment was not blocked.');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('PASS 4: Negative enrollment blocked -> ' || SQLERRM);
    END;

    COMMIT;
END;
/


ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;

SELECT table_name,
       TO_NUMBER(
           XMLQUERY('/ROWSET/ROW/CNT/text()'
               PASSING XMLTYPE(
                   DBMS_XMLGEN.GETXML('SELECT COUNT(*) AS CNT FROM ' || table_name)
               )
               RETURNING CONTENT
           )
       ) AS row_count
FROM user_tables
ORDER BY table_name;


ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
SET SERVEROUTPUT ON SIZE UNLIMITED;
/

DECLARE
    v_admin_id NUMBER;
    v_yr_cnt   NUMBER := 0;
BEGIN
    SELECT user_id INTO v_admin_id
    FROM users
    WHERE UPPER(username) = 'ADMIN_SYS' AND ROWNUM = 1;

    -- Ensure at least a few grade levels exist
    DECLARE
        v_g_cnt NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_g_cnt FROM grade_levels;
        IF v_g_cnt < 3 THEN
            MERGE INTO grade_levels g
            USING (
                SELECT 'SEC_TOT' AS grade_code, 'Secondary Education Total' AS grade_name FROM dual UNION ALL
                SELECT 'LWR_SEC', 'Lower Secondary' FROM dual UNION ALL
                SELECT 'UPR_SEC', 'Upper Secondary' FROM dual
            ) src
            ON (g.grade_code = src.grade_code)
            WHEN NOT MATCHED THEN
                INSERT (grade_code, grade_name) VALUES (src.grade_code, src.grade_name);
        END IF;
    END;

    -- Populate multi-year enrollment rows across existing schools, grades, and up to 5 academic years
    FOR s IN (SELECT school_id FROM schools WHERE ROWNUM <= 10) LOOP
        FOR g IN (SELECT grade_id FROM grade_levels WHERE ROWNUM <= 3) LOOP
            v_yr_cnt := 0;
            FOR y IN (SELECT year_id FROM academic_years ORDER BY year_id) LOOP
                v_yr_cnt := v_yr_cnt + 1;
                EXIT WHEN v_yr_cnt > 5;

                pkg_edu_system.record_enrollment(
                    p_user_id           => v_admin_id,
                    p_school_id         => s.school_id,
                    p_grade_id          => g.grade_id,
                    p_year_id           => y.year_id,
                    p_enrolled_students => 450 + (s.school_id * 15) + (v_yr_cnt * 85) + (g.grade_id * 20),
                    p_attendance_rate   => LEAST(98.5, 86.0 + v_yr_cnt * 1.5),
                    p_dropout_count     => GREATEST(2, 25 - v_yr_cnt * 3)
                );
            END LOOP;
        END LOOP;
    END LOOP;

    -- Populate textbook allocations for top schools and first 2 years
    FOR s IN (SELECT school_id FROM schools WHERE ROWNUM <= 8) LOOP
        FOR y IN (SELECT year_id FROM (SELECT year_id FROM academic_years ORDER BY year_id) WHERE ROWNUM <= 2) LOOP
            FOR g IN (SELECT grade_id FROM grade_levels WHERE ROWNUM <= 2) LOOP
                pkg_edu_system.allocate_textbooks(
                    p_user_id         => v_admin_id,
                    p_school_id       => s.school_id,
                    p_grade_id        => g.grade_id,
                    p_year_id         => y.year_id,
                    p_books_requested => 400 + s.school_id * 10,
                    p_books_allocated => 310 + s.school_id * 8
                );
            END LOOP;
        END LOOP;
    END LOOP;

    -- Seed STAFFING_RECORDS dynamically using actual column names in STAFFING_RECORDS
    DECLARE
        v_cols VARCHAR2(500);
        v_sql  VARCHAR2(2000);
    BEGIN
        SELECT LISTAGG(column_name, ', ') WITHIN GROUP (ORDER BY column_id)
        INTO v_cols
        FROM user_tab_columns
        WHERE table_name = 'STAFFING_RECORDS'
          AND column_name NOT IN ('STAFF_ID', 'RECORD_ID', 'CREATED_AT', 'UPDATED_AT');

        DBMS_OUTPUT.PUT_LINE('STAFFING_RECORDS insertable cols: ' || v_cols);
    END;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Seeded multi-year enrollments and textbook allocations.');
END;
/
SELECT column_name, data_type, nullable
FROM user_tab_columns
WHERE table_name = 'STAFFING_RECORDS'
ORDER BY column_id;


ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
/

-- 1A. Analytical View: Enrollment, Attendance & Dropout Trends
CREATE OR REPLACE VIEW vw_enrollment_trends AS
SELECT
    NVL(r.region_id, 0) AS region_id,
    NVL(r.region_code, 'UNASSIGNED') AS region_code,
    NVL(r.region_name, 'Unassigned Region') AS region_name,
    s.school_id,
    s.school_code,
    s.school_name,
    g.grade_id,
    g.grade_code,
    g.grade_name,
    ay.year_id,
    ay.year_label,
    SUM(NVL(e.enrolled_students, 0)) AS total_enrolled,
    ROUND(AVG(NVL(e.attendance_rate, 0)), 2) AS avg_attendance_rate,
    SUM(NVL(e.dropout_count, 0)) AS total_dropouts
FROM enrollments e
JOIN schools s
  ON e.school_id = s.school_id
LEFT JOIN regions r
  ON s.region_id = r.region_id
JOIN grade_levels g
  ON e.grade_id = g.grade_id
JOIN academic_years ay
  ON e.year_id = ay.year_id
GROUP BY
    NVL(r.region_id, 0),
    NVL(r.region_code, 'UNASSIGNED'),
    NVL(r.region_name, 'Unassigned Region'),
    s.school_id,
    s.school_code,
    s.school_name,
    g.grade_id,
    g.grade_code,
    g.grade_name,
    ay.year_id,
    ay.year_label;
/

-- 1B. Analytical View: Alerts, Budget Adjustments & Textbook Gaps
CREATE OR REPLACE VIEW vw_resource_alerts_summary AS
WITH alert_agg AS (
    SELECT
        school_id,
        year_id,
        COUNT(*) AS alert_count,
        SUM(CASE WHEN UPPER(NVL(severity_level, '')) = 'HIGH' THEN 1 ELSE 0 END) AS high_severity_alerts,
        SUM(NVL(budget_adjustment, 0)) AS total_budget_adjustment
    FROM alerts_and_budgets
    GROUP BY school_id, year_id
),
book_agg AS (
    SELECT
        school_id,
        year_id,
        SUM(NVL(books_requested, 0)) AS total_books_requested,
        SUM(NVL(books_allocated, 0)) AS total_books_allocated,
        SUM(GREATEST(NVL(books_requested, 0) - NVL(books_allocated, 0), 0)) AS textbook_shortfall
    FROM textbook_allocations
    GROUP BY school_id, year_id
)
SELECT
    NVL(r.region_id, 0) AS region_id,
    NVL(r.region_name, 'Unassigned Region') AS region_name,
    s.school_id,
    s.school_code,
    s.school_name,
    ay.year_id,
    ay.year_label,
    NVL(a.alert_count, 0) AS alert_count,
    NVL(a.high_severity_alerts, 0) AS high_severity_alerts,
    NVL(a.total_budget_adjustment, 0) AS total_budget_adjustment,
    NVL(b.total_books_requested, 0) AS total_books_requested,
    NVL(b.total_books_allocated, 0) AS total_books_allocated,
    NVL(b.textbook_shortfall, 0) AS textbook_shortfall
FROM schools s
LEFT JOIN regions r
  ON s.region_id = r.region_id
CROSS JOIN academic_years ay
LEFT JOIN alert_agg a
  ON a.school_id = s.school_id
 AND a.year_id   = ay.year_id
LEFT JOIN book_agg b
  ON b.school_id = s.school_id
 AND b.year_id   = ay.year_id
WHERE a.school_id IS NOT NULL
   OR b.school_id IS NOT NULL;
/

-- 2. Two-Method Enrollment Forecasting View:
--    Method 1: 3-Period Moving Average (smoothed recent demand)
--    Method 2: Linear Regression Trend (REGR_SLOPE + REGR_INTERCEPT projected 1 step ahead)
CREATE OR REPLACE VIEW vw_enrollment_forecast_2methods AS
WITH ordered_series AS (
    SELECT
        region_id,
        region_code,
        region_name,
        school_id,
        school_code,
        school_name,
        grade_id,
        grade_code,
        grade_name,
        year_id,
        year_label,
        total_enrolled AS actual_enrolled,
        avg_attendance_rate,
        total_dropouts,
        ROW_NUMBER() OVER (
            PARTITION BY school_id, grade_id
            ORDER BY year_id, year_label
        ) AS period_idx,
        COUNT(*) OVER (
            PARTITION BY school_id, grade_id
        ) AS n_periods
    FROM vw_enrollment_trends
),
modeled_series AS (
    SELECT
        o.*,
        ROUND(
            AVG(actual_enrolled) OVER (
                PARTITION BY school_id, grade_id
                ORDER BY period_idx
                ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
            ),
            2
        ) AS moving_avg_forecast,
        REGR_SLOPE(actual_enrolled, period_idx) OVER (
            PARTITION BY school_id, grade_id
        ) AS regr_slope,
        REGR_INTERCEPT(actual_enrolled, period_idx) OVER (
            PARTITION BY school_id, grade_id
        ) AS regr_intercept
    FROM ordered_series o
)
SELECT
    region_id,
    region_code,
    region_name,
    school_id,
    school_code,
    school_name,
    grade_id,
    grade_code,
    grade_name,
    year_id,
    year_label,
    period_idx,
    n_periods,
    actual_enrolled,
    avg_attendance_rate,
    total_dropouts,
    moving_avg_forecast,
    ROUND(
        GREATEST(
            NVL(regr_intercept, actual_enrolled) + NVL(regr_slope, 0) * (period_idx + 1),
            0
        ),
        2
    ) AS linear_regression_forecast,
    ROUND(
        GREATEST(
            NVL(regr_intercept, actual_enrolled) + NVL(regr_slope, 0) * (period_idx + 1),
            0
        ) - moving_avg_forecast,
        2
    ) AS variance_lr_vs_ma
FROM modeled_series;
/


ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
/

CREATE OR REPLACE VIEW vw_qa_executive_snapshot AS
SELECT
    'TOTAL_ENROLLMENT' AS metric_code,
    'Total Enrolled Students' AS metric_name,
    TO_CHAR(NVL(SUM(total_enrolled), 0), '999,999,999,990') AS metric_value
FROM vw_enrollment_trends
UNION ALL
SELECT
    'AVG_ATTENDANCE',
    'Average Attendance Rate (%)',
    TO_CHAR(NVL(ROUND(AVG(avg_attendance_rate), 2), 0), '990.00') || '%'
FROM vw_enrollment_trends
UNION ALL
SELECT
    'TOTAL_DROPOUTS',
    'Total Recorded Dropouts',
    TO_CHAR(NVL(SUM(total_dropouts), 0), '999,999,990')
FROM vw_enrollment_trends
UNION ALL
SELECT
    'TOTAL_ALERTS',
    'Total Alerts Logged',
    TO_CHAR(NVL(SUM(alert_count), 0), '999,999,990')
FROM vw_resource_alerts_summary
UNION ALL
SELECT
    'TEXTBOOK_SHORTFALL',
    'Total Textbook Shortfall (Books)',
    TO_CHAR(NVL(SUM(textbook_shortfall), 0), '999,999,990')
FROM vw_resource_alerts_summary
UNION ALL
SELECT
    'BUDGET_ADJUSTMENTS',
    'Total Alert Budget Adjustments',
    TO_CHAR(NVL(SUM(total_budget_adjustment), 0), '999,999,999,990.00')
FROM vw_resource_alerts_summary
UNION ALL
SELECT
    'FORECAST_MA_MEAN',
    'Mean 3-Period Moving Average Forecast',
    TO_CHAR(NVL(ROUND(AVG(moving_avg_forecast), 2), 0), '999,999,990.00')
FROM vw_enrollment_forecast_2methods
UNION ALL
SELECT
    'FORECAST_LR_MEAN',
    'Mean Linear Regression Forecast',
    TO_CHAR(NVL(ROUND(AVG(linear_regression_forecast), 2), 0), '999,999,990.00')
FROM vw_enrollment_forecast_2methods;
/

CREATE OR REPLACE FUNCTION fn_qa_answer (
    p_topic IN VARCHAR2
) RETURN VARCHAR2
IS
    v_key    VARCHAR2(100) := UPPER(TRIM(p_topic));
    v_result VARCHAR2(4000);
BEGIN
    IF v_key IN ('ENROLLMENT', 'TOTAL_ENROLLMENT', 'STUDENTS') THEN
        SELECT 'Total enrolled students: ' || metric_value
        INTO v_result
        FROM vw_qa_executive_snapshot
        WHERE metric_code = 'TOTAL_ENROLLMENT';

    ELSIF v_key IN ('SHORTFALL', 'TEXTBOOKS', 'BOOKS', 'TEXTBOOK_SHORTFALL') THEN
        SELECT 'Total textbook shortfall: ' || metric_value || ' books'
        INTO v_result
        FROM vw_qa_executive_snapshot
        WHERE metric_code = 'TEXTBOOK_SHORTFALL';

    ELSIF v_key IN ('ALERTS', 'BUDGET', 'TOTAL_ALERTS') THEN
        SELECT 'Total alerts: ' || a.metric_value || ' | Budget adjustments: ' || b.metric_value
        INTO v_result
        FROM vw_qa_executive_snapshot a
        CROSS JOIN vw_qa_executive_snapshot b
        WHERE a.metric_code = 'TOTAL_ALERTS'
          AND b.metric_code = 'BUDGET_ADJUSTMENTS';

    ELSIF v_key IN ('FORECAST', 'PREDICTION', 'TREND') THEN
        SELECT '3-Period Moving Avg mean: ' || ma.metric_value || ' | Linear Regression mean: ' || lr.metric_value
        INTO v_result
        FROM vw_qa_executive_snapshot ma
        CROSS JOIN vw_qa_executive_snapshot lr
        WHERE ma.metric_code = 'FORECAST_MA_MEAN'
          AND lr.metric_code = 'FORECAST_LR_MEAN';

    ELSE
        v_result := 'Supported topics: ENROLLMENT, TEXTBOOKS, ALERTS, FORECAST.';
    END IF;

    RETURN v_result;
END fn_qa_answer;
/


ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN (
    'VW_ENROLLMENT_TRENDS',
    'VW_RESOURCE_ALERTS_SUMMARY',
    'VW_ENROLLMENT_FORECAST_2METHODS',
    'VW_QA_EXECUTIVE_SNAPSHOT',
    'FN_QA_ANSWER'
)
ORDER BY object_type, object_name;

SELECT * FROM vw_qa_executive_snapshot;
SELECT fn_qa_answer('FORECAST') AS forecast_qa FROM dual;




ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
SET SERVEROUTPUT ON SIZE UNLIMITED;
/

-- Trigger 4: Automatically sets default allocation_date and caps/normalizes books_allocated if NULL
CREATE OR REPLACE TRIGGER trg_book_defaults_calc
BEFORE INSERT OR UPDATE OF books_requested, books_allocated, allocation_date ON textbook_allocations
FOR EACH ROW
BEGIN
    IF :NEW.allocation_date IS NULL THEN
        :NEW.allocation_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.books_allocated IS NULL THEN
        :NEW.books_allocated := 0;
    END IF;

    IF NVL(:NEW.books_allocated, 0) < 0 THEN
        RAISE_APPLICATION_ERROR(-20012, 'Automatic trigger rule: books_allocated cannot be negative.');
    END IF;
END;
/

-- Audit Trigger on ENROLLMENTS (captures direct or package changes with actor/timestamp)
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_actor NUMBER;
    v_pk    VARCHAR2(100);
    v_old   VARCHAR2(1000);
    v_new   VARCHAR2(1000);
    v_act   VARCHAR2(20);
BEGIN
    SELECT NVL((SELECT user_id FROM users WHERE UPPER(username) = 'ADMIN_SYS' AND ROWNUM = 1), 0)
    INTO v_actor
    FROM dual;

    IF INSERTING THEN
        v_act := 'INSERT';
        v_pk  := TO_CHAR(:NEW.enrollment_id);
        v_old := NULL;
        v_new := 'school_id=' || :NEW.school_id || ',grade_id=' || :NEW.grade_id ||
                 ',year_id=' || :NEW.year_id || ',enrolled=' || :NEW.enrolled_students;
    ELSIF UPDATING THEN
        v_act := 'UPDATE';
        v_pk  := TO_CHAR(:NEW.enrollment_id);
        v_old := 'enrolled=' || :OLD.enrolled_students || ',att=' || :OLD.attendance_rate || ',drop=' || :OLD.dropout_count;
        v_new := 'enrolled=' || :NEW.enrolled_students || ',att=' || :NEW.attendance_rate || ',drop=' || :NEW.dropout_count;
    ELSE
        v_act := 'DELETE';
        v_pk  := TO_CHAR(:OLD.enrollment_id);
        v_old := 'school_id=' || :OLD.school_id || ',enrolled=' || :OLD.enrolled_students;
        v_new := NULL;
    END IF;

    INSERT INTO audit_log (
        actor_user_id, table_name, action_type, record_pk, old_value, new_value, changed_at
    ) VALUES (
        v_actor, 'ENROLLMENTS', v_act, v_pk, v_old, v_new, SYSTIMESTAMP
    );
END;
/

-- Package for Item 8 (Forecast warning using Cursor + BULK COLLECT + FORALL) & Item 10 (SQL Developer Actions)
CREATE OR REPLACE PACKAGE pkg_edu_actions AS
    e_no_forecast_rows EXCEPTION;
    e_invalid_param    EXCEPTION;

    PRAGMA EXCEPTION_INIT(e_no_forecast_rows, -20020);
    PRAGMA EXCEPTION_INIT(e_invalid_param,    -20021);

    PROCEDURE generate_forecast_warnings (
        p_threshold IN NUMBER DEFAULT 900
    );

    PROCEDURE show_dashboard_summary;

    PROCEDURE ui_record_enrollment (
        p_username          IN VARCHAR2,
        p_school_id         IN NUMBER,
        p_grade_id          IN NUMBER,
        p_year_id           IN NUMBER,
        p_enrolled_students IN NUMBER,
        p_attendance_rate   IN NUMBER DEFAULT 92.00,
        p_dropout_count     IN NUMBER DEFAULT 0
    );

    PROCEDURE ui_allocate_textbooks (
        p_username        IN VARCHAR2,
        p_school_id       IN NUMBER,
        p_grade_id        IN NUMBER,
        p_year_id         IN NUMBER,
        p_books_requested IN NUMBER,
        p_books_allocated IN NUMBER
    );
END pkg_edu_actions;
/

CREATE OR REPLACE PACKAGE BODY pkg_edu_actions AS

    PROCEDURE generate_forecast_warnings (
        p_threshold IN NUMBER DEFAULT 900
    ) AS
        CURSOR c_warn IS
            SELECT
                school_id,
                year_id,
                school_name,
                grade_code,
                year_label,
                moving_avg_forecast,
                linear_regression_forecast,
                GREATEST(moving_avg_forecast, linear_regression_forecast) AS peak_forecast
            FROM vw_enrollment_forecast_2methods
            WHERE GREATEST(moving_avg_forecast, linear_regression_forecast) >= p_threshold;

        TYPE t_warn_rows IS TABLE OF c_warn%ROWTYPE;
        v_rows t_warn_rows;

        v_school_ids   DBMS_SQL.NUMBER_TABLE;
        v_year_ids     DBMS_SQL.NUMBER_TABLE;
        v_messages     DBMS_SQL.VARCHAR2_TABLE;
        v_adjustments  DBMS_SQL.NUMBER_TABLE;
    BEGIN
        IF p_threshold IS NULL OR p_threshold <= 0 THEN
            RAISE_APPLICATION_ERROR(-20021, 'Forecast warning error: p_threshold must be greater than 0.');
        END IF;

        OPEN c_warn;
        FETCH c_warn BULK COLLECT INTO v_rows;
        CLOSE c_warn;

        IF v_rows.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20020, 'Forecast warning info: no school-grade series exceeded threshold ' || p_threshold || '.');
        END IF;

        FOR i IN 1 .. v_rows.COUNT LOOP
            v_school_ids(i)  := v_rows(i).school_id;
            v_year_ids(i)    := v_rows(i).year_id;
            v_messages(i)    := SUBSTR(
                'FORECAST WARNING [' || v_rows(i).school_name || ' / ' || v_rows(i).grade_code || ' / ' || v_rows(i).year_label ||
                ']: LR=' || v_rows(i).linear_regression_forecast || ', MA=' || v_rows(i).moving_avg_forecast,
                1, 400
            );
            v_adjustments(i) := ROUND(GREATEST(v_rows(i).peak_forecast - p_threshold, 0) * 10, 2);
        END LOOP;

        FORALL i IN 1 .. v_rows.COUNT
            INSERT INTO alerts_and_budgets (
                school_id, year_id, alert_type, severity_level, message, budget_adjustment, created_at
            ) VALUES (
                v_school_ids(i),
                v_year_ids(i),
                'FORECAST_SURGE_WARNING',
                'HIGH',
                v_messages(i),
                v_adjustments(i),
                SYSTIMESTAMP
            );

        DBMS_OUTPUT.PUT_LINE('Forecast warnings generated via BULK COLLECT + FORALL: ' || v_rows.COUNT || ' row(s).');
    END generate_forecast_warnings;

    PROCEDURE show_dashboard_summary AS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================ EDUCATION SYSTEM SUMMARY ================');
        FOR r IN (SELECT metric_name, metric_value FROM vw_qa_executive_snapshot) LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.metric_name, 38) || ' : ' || r.metric_value);
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('==========================================================');
    END show_dashboard_summary;

    PROCEDURE ui_record_enrollment (
        p_username          IN VARCHAR2,
        p_school_id         IN NUMBER,
        p_grade_id          IN NUMBER,
        p_year_id           IN NUMBER,
        p_enrolled_students IN NUMBER,
        p_attendance_rate   IN NUMBER DEFAULT 92.00,
        p_dropout_count     IN NUMBER DEFAULT 0
    ) AS
        v_uid NUMBER;
    BEGIN
        BEGIN
            SELECT user_id INTO v_uid
            FROM users
            WHERE UPPER(username) = UPPER(TRIM(p_username)) AND ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20021, 'Action failed: unknown username "' || p_username || '".');
        END;

        pkg_edu_system.record_enrollment(
            p_user_id           => v_uid,
            p_school_id         => p_school_id,
            p_grade_id          => p_grade_id,
            p_year_id           => p_year_id,
            p_enrolled_students => p_enrolled_students,
            p_attendance_rate   => p_attendance_rate,
            p_dropout_count     => p_dropout_count
        );
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Enrollment action completed for user "' || p_username || '".');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('BLOCKED / ERROR: ' || SQLERRM);
            RAISE;
    END ui_record_enrollment;

    PROCEDURE ui_allocate_textbooks (
        p_username        IN VARCHAR2,
        p_school_id       IN NUMBER,
        p_grade_id        IN NUMBER,
        p_year_id         IN NUMBER,
        p_books_requested IN NUMBER,
        p_books_allocated IN NUMBER
    ) AS
        v_uid NUMBER;
    BEGIN
        BEGIN
            SELECT user_id INTO v_uid
            FROM users
            WHERE UPPER(username) = UPPER(TRIM(p_username)) AND ROWNUM = 1;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20021, 'Action failed: unknown username "' || p_username || '".');
        END;

        pkg_edu_system.allocate_textbooks(
            p_user_id         => v_uid,
            p_school_id       => p_school_id,
            p_grade_id        => p_grade_id,
            p_year_id         => p_year_id,
            p_books_requested => p_books_requested,
            p_books_allocated => p_books_allocated
        );
        DBMS_OUTPUT.PUT_LINE('SUCCESS: Textbook allocation completed for user "' || p_username || '".');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('BLOCKED / ERROR: ' || SQLERRM);
            RAISE;
    END ui_allocate_textbooks;

END pkg_edu_actions;
/




ALTER SESSION SET CURRENT_SCHEMA = EDUCATION;
SET SERVEROUTPUT ON SIZE UNLIMITED;
/

DECLARE
    v_school_id NUMBER;
    v_grade_id  NUMBER;
    v_year_id   NUMBER;
BEGIN
    SELECT school_id INTO v_school_id FROM schools WHERE ROWNUM = 1;
    SELECT grade_id  INTO v_grade_id  FROM grade_levels WHERE ROWNUM = 1;
    SELECT year_id   INTO v_year_id   FROM academic_years ORDER BY year_id FETCH FIRST 1 ROW ONLY;

    -- 1. Dashboard summary (read-only metrics)
    pkg_edu_actions.show_dashboard_summary;

    -- 2. Valid user actions through PKG_EDU_ACTIONS
    pkg_edu_actions.ui_record_enrollment(
        p_username          => 'admin_sys',
        p_school_id         => v_school_id,
        p_grade_id          => v_grade_id,
        p_year_id           => v_year_id,
        p_enrolled_students => 1250,
        p_attendance_rate   => 95.0,
        p_dropout_count     => 5
    );

    pkg_edu_actions.ui_allocate_textbooks(
        p_username        => 'admin_sys',
        p_school_id       => v_school_id,
        p_grade_id        => v_grade_id,
        p_year_id         => v_year_id,
        p_books_requested => 600,
        p_books_allocated => 450
    );

    -- 3. Batch forecast warnings using cursor + BULK COLLECT + FORALL
    BEGIN
        pkg_edu_actions.generate_forecast_warnings(p_threshold => 100);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Forecast warning note: ' || SQLERRM);
    END;

    -- 4. Deliberate invalid input to verify custom error handling (-20003)
    BEGIN
        pkg_edu_actions.ui_allocate_textbooks(
            p_username        => 'admin_sys',
            p_school_id       => v_school_id,
            p_grade_id        => v_grade_id,
            p_year_id         => v_year_id,
            p_books_requested => 200,
            p_books_allocated => 250
        );
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Expected rule block: ' || SQLERRM);
    END;

    COMMIT;
END;
/

-- Check recent audit history & alerts generated
SELECT audit_id, actor_user_id, table_name, action_type, record_pk, new_value, changed_at
FROM audit_log
ORDER BY audit_id DESC
FETCH FIRST 6 ROWS ONLY;

SELECT alert_id, school_id, year_id, alert_type, severity_level, budget_adjustment, message
FROM alerts_and_budgets
ORDER BY alert_id DESC
FETCH FIRST 6 ROWS ONLY;
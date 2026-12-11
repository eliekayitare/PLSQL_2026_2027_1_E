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

-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1
-- Author : Bintou Adam Abakar  ID: 28878
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
    v_email   VARCHAR2(200);
BEGIN
    IF :NEW.first_name IS NOT NULL THEN
        :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    END IF;

    IF :NEW.last_name IS NOT NULL THEN
        :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    END IF;

    IF :NEW.first_name IS NULL OR :NEW.last_name IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'First name and last name are required'
        );
    END IF;

    IF :NEW.email IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'E-mail is required'
        );
    END IF;

    v_email := LOWER(TRIM(:NEW.email));
    :NEW.email := v_email;

    v_at_pos := INSTR(v_email, '@');
    IF v_at_pos <= 1 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid e-mail format: ' || v_email
        );
    END IF;

    v_dot_pos := INSTR(v_email, '.', v_at_pos + 1);
    IF v_dot_pos = 0 OR v_dot_pos = LENGTH(v_email) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid e-mail domain: ' || v_email
        );
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END;
/

-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11
-- Author : Bintou Adam Abakar  ID: 28878
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_level_num   NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    BEGIN
        SELECT status, NVL(gpa, 0)
        INTO v_status, v_gpa
        FROM students
        WHERE student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let foreign key handle missing student
    END;

    IF v_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' status is ' || v_status
        );
    END IF;

    BEGIN
        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN; -- Let foreign key handle missing course
    END;

    -- Extract numeric part of course_code (e.g., CS501 -> 501) for 500-level rule R11
    BEGIN
        v_level_num := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
        IF v_level_num >= 500 AND v_gpa < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= 3.0 (student GPA: ' || TO_CHAR(v_gpa, 'FM90.00') || ')'
            );
        END IF;
    EXCEPTION
        WHEN VALUE_ERROR THEN
            NULL;
    END;
END;
/

-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6
-- Author : Bintou Adam Abakar  ID: 28878
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: Grade cannot be changed on its own without changing score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, '$$') <> NVL(:OLD.grade, '$$') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Cannot modify grade directly without updating score'
            );
        END IF;
    END IF;

    -- R5: Score range check (0..100), rounding to nearest 0.5, and grade derivation
    IF INSERTING OR UPDATING('SCORE') THEN
        IF :NEW.score IS NULL THEN
            :NEW.grade := NULL;
        ELSE
            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score ' || :NEW.score || ' is outside 0..100'
                );
            END IF;

            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        END IF;
    END IF;
END;
/

-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE  Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9
-- Author : Bintou Adam Abakar  ID: 28878
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enrollments NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_total_enrollments
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_total_enrollments > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' has ' || v_total_enrollments || ' enrollment(s)'
            );
        END IF;
    END IF;

    IF UPDATING('MAX_STUDENTS') THEN
        IF :NEW.max_students < 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'max_students cannot be negative'
            );
        END IF;

        SELECT COUNT(*)
        INTO v_active_enrollments
        FROM enrollments
        WHERE course_id = :NEW.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_active_enrollments THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :NEW.course_code || ' has ' || v_active_enrollments ||
                ' Active enrollments (requested max_students: ' || :NEW.max_students || ')'
            );
        END IF;
    END IF;
END;
/
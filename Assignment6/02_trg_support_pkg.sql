-- ============================================================================
-- File:   03_validation_triggers.sql
-- Phase:  Phase 2 - Row-Level Validation Triggers (BEFORE)
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Dukuze Hubert Tobi | ID: 29673
-- ============================================================================

-- ============================================================================
-- TRIGGER: trg_students_validate
-- Table  : STUDENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE
-- Rules  : R1
-- Author : ukuze Hubert Tobi   ID: 29673
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Normalize names (trimmed, proper case) and email (trimmed, lowercase)
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- Validate email: must not be null, must contain '@', and must contain '.' after '@'
    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') <= 1
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid e-mail address "' || NVL(:NEW.email, 'NULL') || '"'
        );
    END IF;

    -- Default missing status to 'Active'
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Validate allowed status values
    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status "' || :NEW.status || '"'
        );
    END IF;
END trg_students_validate;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT
-- Rules  : R2, R3, R11
-- Author : Manzi Dickson  ID: 29863
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: Default enrollment_date and status when omitted
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Look up student status and GPA (foreign key handles missing student_id)
    SELECT status, gpa
      INTO v_student_status, v_student_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    -- R3: Only Active students may be enrolled
    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_student_status
        );
    END IF;

    -- Look up course code (foreign key handles missing course_id)
    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    -- R11: 500-level courses require GPA >= 3.0
    IF REGEXP_LIKE(v_course_code, '5[0-9]{2}$') AND NVL(v_student_gpa, 0) < 3.0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Course ' || v_course_code || ' requires GPA >= 3.0 (student GPA: ' || NVL(TO_CHAR(v_student_gpa, '0.00'), 'NULL') || ')'
        );
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        -- Let the database foreign-key constraint report missing parent rows
        NULL;
END trg_enrollments_before_insert;
/

-- ============================================================================
-- TRIGGER: trg_enrollments_score
-- Table  : ENROLLMENTS
-- Timing : BEFORE  Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules  : R5, R6
-- Author : Manzi Dickson  ID: 29863
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: A grade can never be changed on its own without changing the score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, '~') <> NVL(:OLD.grade, '~') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Cannot modify grade directly without updating score'
            );
        END IF;
    END IF;

    -- R5: Validate score range, round to nearest 0.5, and derive letter grade
    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' is outside valid range 0..100'
            );
        END IF;

        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END trg_enrollments_score;
/

-- ============================================================================
-- TRIGGER: trg_courses_protect
-- Table  : COURSES
-- Timing : BEFORE  Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules  : R9
-- Author : Manzi Dickson  ID: 29863
-- ============================================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enrollments  PLS_INTEGER;
    v_active_enrollments PLS_INTEGER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_total_enrollments
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_total_enrollments > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' still has ' || v_total_enrollments || ' enrollment(s)'
            );
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
          INTO v_active_enrollments
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status = 'Active';

        IF :NEW.max_students < v_active_enrollments THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'New max_students (' || :NEW.max_students || ') is below ' || v_active_enrollments || ' active enrollment(s) for ' || :OLD.course_code
            );
        END IF;
    END IF;
END trg_courses_protect;
/
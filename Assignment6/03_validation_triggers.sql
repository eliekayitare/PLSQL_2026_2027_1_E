-- ============================================================================
-- SCRIPT  : 03_validation_triggers.sql
-- PURPOSE : Phase 2 - Row-Level Validation Triggers (BEFORE)
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : cleans student names/email, defaults status to Active, validates email and status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
    BEFORE INSERT OR UPDATE ON students
    FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    -- Normalize names and e-mail before storing
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- Default missing status to 'Active'
    IF TRIM(:NEW.status) IS NULL THEN
        :NEW.status := reg_constants_pkg.c_student_active;
    ELSE
        :NEW.status := TRIM(:NEW.status);
    END IF;

    -- Validate e-mail: must contain '@' and a '.' after '@'
    IF :NEW.email IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'E-mail address is required'
        );
    END IF;

    v_at_pos  := INSTR(:NEW.email, '@');
    v_dot_pos := CASE WHEN v_at_pos > 0 THEN INSTR(:NEW.email, '.', v_at_pos + 1) ELSE 0 END;

    IF v_at_pos <= 1 OR v_dot_pos = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid e-mail format: ' || :NEW.email
        );
    END IF;

    -- Validate status against allowed values
    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END trg_students_validate;
/

SHOW ERRORS TRIGGER trg_students_validate;

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : defaults enrollment_date and status, enforces Active status and 500-level GPA >= 3.0
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
    BEFORE INSERT ON enrollments
    FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_level_digit    VARCHAR2(1);
BEGIN
    -- Rule R2: Default missing enrollment_id, enrollment_date, and status
    IF :NEW.enrollment_id IS NULL THEN
        :NEW.enrollment_id := enrollment_seq.NEXTVAL;
    END IF;

    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;

    IF TRIM(:NEW.status) IS NULL THEN
        :NEW.status := reg_constants_pkg.c_enrollment_active;
    END IF;

    -- Look up student status and GPA (FK constraint handles unknown student_id)
    BEGIN
        SELECT status, gpa
        INTO   v_student_status, v_student_gpa
        FROM   students
        WHERE  student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    -- Rule R3: Only Active students may be enrolled
    IF v_student_status <> reg_constants_pkg.c_student_active THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_student_status
        );
    END IF;

    -- Look up course_code (FK constraint handles unknown course_id)
    BEGIN
        SELECT course_code
        INTO   v_course_code
        FROM   courses
        WHERE  course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    -- Rule R11: 500-level courses require GPA >= 3.00
    v_level_digit := SUBSTR(REGEXP_SUBSTR(v_course_code, '[0-9]+'), 1, 1);
    IF v_level_digit = reg_constants_pkg.c_high_level_digit THEN
        IF v_student_gpa IS NULL OR v_student_gpa < reg_constants_pkg.c_min_gpa_500level THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                v_course_code || ' requires GPA >= ' ||
                TO_CHAR(reg_constants_pkg.c_min_gpa_500level, 'FM0.0') ||
                ' (student ' || :NEW.student_id || ' has GPA ' ||
                NVL(TO_CHAR(v_student_gpa, 'FM0.00'), 'NULL') || ')'
            );
        END IF;
    END IF;
END trg_enrollments_before_insert;
/

SHOW ERRORS TRIGGER trg_enrollments_before_insert;

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : forbids standalone grade edits, validates/rounds score, and derives letter grade
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
    BEFORE INSERT OR UPDATE OF score, grade ON enrollments
    FOR EACH ROW
BEGIN
    -- Rule R6: Grade cannot be changed on its own without updating score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Cannot modify grade directly; update score instead'
        );
    END IF;

    IF INSERTING AND :NEW.score IS NULL AND :NEW.grade IS NOT NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Cannot supply a grade when score is NULL'
        );
    END IF;

    -- Rule R5: Score must be between 0 and 100, rounded to 0.5, and grade derived from it
    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < reg_constants_pkg.c_min_score
           OR :NEW.score > reg_constants_pkg.c_max_score THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' must be between ' ||
                reg_constants_pkg.c_min_score || ' and ' || reg_constants_pkg.c_max_score
            );
        END IF;

        :NEW.score := reg_util_pkg.round_score(:NEW.score);
    END IF;

    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

SHOW ERRORS TRIGGER trg_enrollments_score;

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : blocks deleting courses with enrollments and prevents shrinking max_students below Active count
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
    BEFORE DELETE OR UPDATE OF max_students ON courses
    FOR EACH ROW
DECLARE
    v_total_enr  NUMBER;
    v_active_enr NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO   v_total_enr
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_total_enr > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' still has ' || v_total_enr || ' enrollment(s)'
            );
        END IF;
    ELSIF UPDATING THEN
        SELECT COUNT(*)
        INTO   v_active_enr
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = reg_constants_pkg.c_enrollment_active;

        IF :NEW.max_students IS NULL OR :NEW.max_students < v_active_enr THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_active_enr ||
                ' Active enrollment(s); cannot set max_students to ' ||
                NVL(TO_CHAR(:NEW.max_students), 'NULL')
            );
        END IF;
    END IF;
END trg_courses_protect;
/

SHOW ERRORS TRIGGER trg_courses_protect;

-- Verification: Confirm all 4 Phase 2 triggers compiled cleanly and are ENABLED
SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN (
           'TRG_STUDENTS_VALIDATE',
           'TRG_ENROLLMENTS_BEFORE_INSERT',
           'TRG_ENROLLMENTS_SCORE',
           'TRG_COURSES_PROTECT'
       )
ORDER BY trigger_name;

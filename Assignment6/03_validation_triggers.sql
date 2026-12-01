-- =========================================================
-- AUCA - Database Development with PL/SQL
-- Assignment 6: Guarding the Registrar Data - Triggers
-- Phase 2: Row-level validation triggers (BEFORE)
-- Author: Jarwin Worquie Monboe | ID: 26233
-- =========================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : Clean names and e-mail, default and check status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at PLS_INTEGER;
BEGIN
    -- Clean the values (assigning to :NEW changes what is stored)
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));
    :NEW.status     := INITCAP(TRIM(:NEW.status));

    -- Missing status becomes Active
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- Status must be one of the four allowed values
    IF :NEW.status NOT IN (reg_constants_pkg.c_status_active,
                           reg_constants_pkg.c_status_inactive,
                           trg_support_pkg.c_status_suspended,
                           trg_support_pkg.c_status_graduated) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'status ''' || :NEW.status || ''' is not allowed');
    END IF;

    -- E-mail (when given) needs an '@' and a '.' after it
    IF :NEW.email IS NOT NULL THEN
        v_at := INSTR(:NEW.email, '@');
        IF v_at < 2 OR INSTR(:NEW.email, '.', v_at + 1) = 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'e-mail ''' || :NEW.email || ''' is not valid');
        END IF;
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : Default date/status, check student status and GPA
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
BEGIN
    -- R2: defaults
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- The foreign keys reject unknown students/courses, so just skip here
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
        FROM   students
        WHERE  student_id = :NEW.student_id;

        SELECT course_code INTO v_code
        FROM   courses
        WHERE  course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    -- R3: only Active students may be enrolled
    IF NVL(v_status, '?') <> reg_constants_pkg.c_status_active THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'student ' || :NEW.student_id || ' has status ' || NVL(v_status, 'NULL'));
    END IF;

    -- R11: 500-level courses (course code ends in 500-599) need GPA >= 3.0
    IF REGEXP_LIKE(v_code, '[0-9]{3}$')
       AND TO_NUMBER(SUBSTR(v_code, -3)) BETWEEN 500 AND 599
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_level_500_min_gpa
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            v_code || ' needs GPA ' || reg_constants_pkg.c_level_500_min_gpa ||
            ', student ' || :NEW.student_id || ' has ' || NVL(TO_CHAR(v_gpa), 'no GPA'));
    END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : Validate and round the score, derive the grade
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
    -- R6: the grade can only change together with the score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'enrollment ' || :OLD.enrollment_id);
    END IF;

    -- R5: score range
    IF :NEW.score IS NOT NULL AND
       (:NEW.score < reg_constants_pkg.c_min_score OR
        :NEW.score > reg_constants_pkg.c_max_score)
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'score ' || :NEW.score || ' is outside ' ||
            reg_constants_pkg.c_min_score || ' to ' || reg_constants_pkg.c_max_score);
    END IF;

    -- R5: round the score and always derive the grade from it
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : Protect courses that are in use or would become too small
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Jarwin Worquie Monboe | ID: 26233
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count PLS_INTEGER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' has ' || v_count || ' enrollment(s)');
        END IF;

    ELSIF UPDATING THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status = reg_constants_pkg.c_status_active;

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_count ||
                ' Active enrollments, max_students cannot be ' || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/

SHOW ERRORS
SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;

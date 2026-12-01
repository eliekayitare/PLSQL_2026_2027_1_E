-- ===========================================
-- SCRIPT  : 03_validation_triggers.sql
-- Phase   : 2 - Row-level validation triggers (BEFORE)
-- Purpose : trg_students_validate, trg_enrollments_before_insert,
--           trg_enrollments_score, trg_courses_protect
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : clean names and e-mail, default and check the status,
--           reject an invalid e-mail or status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := trg_support_pkg.c_status_active;
    END IF;

    IF :NEW.email IS NOT NULL THEN
        v_at := INSTR(:NEW.email, '@');
        IF v_at = 0 OR INSTR(:NEW.email, '.', v_at + 1) = 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                        'e-mail ''' || :NEW.email || ''' needs an @ and a . after it');
        END IF;
    END IF;

    IF :NEW.status NOT IN (trg_support_pkg.c_status_active,
                           trg_support_pkg.c_status_inactive,
                           trg_support_pkg.c_status_suspended,
                           trg_support_pkg.c_status_graduated) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'status ''' || :NEW.status || ''' is not allowed');
    END IF;
END trg_students_validate;
/
SHOW ERRORS TRIGGER trg_students_validate

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : default date and status, only Active students,
--           GPA 3.0 needed for 500-level courses
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_level  NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_enrollment_active;
    END IF;

    BEGIN
        SELECT status, gpa
        INTO   v_status, v_gpa
        FROM   students
        WHERE  student_id = :NEW.student_id;

        SELECT course_code
        INTO   v_code
        FROM   courses
        WHERE  course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    IF v_status <> trg_support_pkg.c_status_active THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'student ' || :NEW.student_id || ' is ' || v_status);
    END IF;

    v_level := TRUNC(TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+'))
                     / reg_constants_pkg.c_level_size)
               * reg_constants_pkg.c_level_size;

    IF v_level = reg_constants_pkg.c_restricted_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500_level THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    v_code || ' needs ' || TO_CHAR(reg_constants_pkg.c_min_gpa_500_level, 'FM0.0')
                                    || ', student ' || :NEW.student_id || ' has '
                                    || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'no GPA'));
    END IF;
END trg_enrollments_before_insert;
/
SHOW ERRORS TRIGGER trg_enrollments_before_insert

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : check and round the score, always derive the grade,
--           block a grade change without a score change
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'enrollment ' || :OLD.enrollment_id || ' grade '
                                    || NVL(:OLD.grade, 'NULL') || ' -> ' || NVL(:NEW.grade, 'NULL')
                                    || ' without a new score');
    END IF;

    IF :NEW.score < reg_constants_pkg.c_score_min
       OR :NEW.score > reg_constants_pkg.c_score_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                    'score ' || :NEW.score || ' must be between '
                                    || reg_constants_pkg.c_score_min || ' and '
                                    || reg_constants_pkg.c_score_max);
    END IF;

    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/
SHOW ERRORS TRIGGER trg_enrollments_score

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : block deleting a course that has enrollments and
--           lowering max_students below the Active enrollments
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count PLS_INTEGER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                        :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
        END IF;
    ELSIF UPDATING THEN
        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = reg_constants_pkg.c_enrollment_active;

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                        :OLD.course_code || ' has ' || v_count
                                        || ' Active enrollments, max_students cannot be '
                                        || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/
SHOW ERRORS TRIGGER trg_courses_protect

COLUMN trigger_name     FORMAT A32
COLUMN table_name       FORMAT A12
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A28
COLUMN status           FORMAT A9

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER BY table_name, trigger_name;

SELECT object_name, status
FROM   user_objects
WHERE  object_type = 'TRIGGER'
AND    object_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                       'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER BY object_name;
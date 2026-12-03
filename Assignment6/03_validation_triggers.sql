SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Buregeya Teta Samuella | ID: 28288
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
    :NEW.status     := NVL(TRIM(:NEW.status), reg_constants_pkg.c_student_active);

    IF :NEW.email IS NOT NULL THEN
        v_at := INSTR(:NEW.email, '@');
        IF v_at = 0 OR INSTR(:NEW.email, '.', v_at) = 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                        'invalid e-mail ' || :NEW.email);
        END IF;
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'invalid status ' || :NEW.status);
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Buregeya Teta Samuella | ID: 28288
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
    :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
    :NEW.status          := NVL(:NEW.status, reg_constants_pkg.c_enrollment_active);

    SELECT MAX(status), MAX(gpa)
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    IF v_status IS NOT NULL AND v_status <> reg_constants_pkg.c_student_active THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'student ' || :NEW.student_id || ' is ' || v_status);
    END IF;

    SELECT MAX(course_code)
      INTO v_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    IF v_code IS NOT NULL AND REGEXP_SUBSTR(v_code, '[0-9]+') IS NOT NULL THEN
        v_level := TRUNC(TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) / 100) * 100;
        IF v_level = reg_constants_pkg.c_advanced_level
           AND v_gpa < reg_constants_pkg.c_min_gpa_advanced THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                        'student ' || :NEW.student_id || ' has GPA ' || v_gpa
                                        || ' for ' || v_code);
        END IF;
    END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Buregeya Teta Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'enrollment ' || :OLD.enrollment_id);
    END IF;

    IF :NEW.score IS NOT NULL
       AND (:NEW.score < reg_constants_pkg.c_min_score
            OR :NEW.score > reg_constants_pkg.c_max_score) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                    'score ' || :NEW.score || ' is outside '
                                    || reg_constants_pkg.c_min_score || ' to '
                                    || reg_constants_pkg.c_max_score);
    END IF;

    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Buregeya Teta Samuella | ID: 28288
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                        :OLD.course_code || ' has ' || v_count || ' enrollments');
        END IF;
    ELSIF UPDATING THEN
        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status    = reg_constants_pkg.c_enrollment_active;

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                        :OLD.course_code || ' has ' || v_count
                                        || ' Active enrollments, new maximum is ' || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/

SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
 ORDER BY trigger_name;

SELECT name, type, line, text
  FROM user_errors
 WHERE type = 'TRIGGER';

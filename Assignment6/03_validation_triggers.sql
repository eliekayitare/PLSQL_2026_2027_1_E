-- ===========================================
-- SCRIPT  : 03_validation_triggers.sql
-- Purpose : Phase 2 BEFORE row-level validation triggers
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 160;

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : SEBATWARE Bonny | ID: 28321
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
    :NEW.status     := NVL(TRIM(:NEW.status), reg_constants_pkg.c_status_active);

    v_at := INSTR(:NEW.email, '@');
    IF :NEW.email IS NULL OR v_at = 0 OR INSTR(:NEW.email, '.', v_at + 1) = 0 THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
            'e-mail "' || :NEW.email || '" must contain @ and a dot after it');
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
            'status "' || :NEW.status || '" is not allowed');
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_course_num  NUMBER;
BEGIN
    :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
    :NEW.status          := NVL(:NEW.status, reg_constants_pkg.c_status_active);

    SELECT status, NVL(gpa, 0)
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    IF v_status <> reg_constants_pkg.c_status_active THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
            'student ' || :NEW.student_id || ' is ' || v_status);
    END IF;

    v_course_num := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));
    IF TRUNC(v_course_num / 100) = 5
       AND v_gpa < reg_constants_pkg.c_min_gpa_500_level THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
            v_course_code || ' needs GPA ' || reg_constants_pkg.c_min_gpa_500_level ||
            ', student ' || :NEW.student_id || ' has ' || v_gpa);
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE')
       AND NVL(:NEW.grade, '-') <> NVL(:OLD.grade, '-') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
            'enrollment ' || :OLD.enrollment_id || ' grade ' || :OLD.grade ||
            ' -> ' || :NEW.grade);
    END IF;

    IF :NEW.score < reg_constants_pkg.c_score_min
       OR :NEW.score > reg_constants_pkg.c_score_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
            :NEW.score || ' is outside ' || reg_constants_pkg.c_score_min ||
            ' to ' || reg_constants_pkg.c_score_max);
    END IF;

    IF INSERTING OR UPDATING('SCORE') THEN
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count PLS_INTEGER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' still has ' || v_count || ' enrollments');
        END IF;
    ELSIF UPDATING THEN
        SELECT COUNT(*)
          INTO v_count
          FROM enrollments
         WHERE course_id = :NEW.course_id
           AND status    = reg_constants_pkg.c_status_active;

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                :NEW.course_code || ' has ' || v_count ||
                ' Active enrollments, max_students cannot be ' || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/

SELECT trigger_name, table_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
 ORDER BY table_name, trigger_name;

SELECT object_name, status
  FROM user_objects
 WHERE object_type = 'TRIGGER'
   AND object_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                       'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
 ORDER BY object_name;

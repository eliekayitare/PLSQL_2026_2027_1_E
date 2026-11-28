-- ============================================================================
-- 03_validation_triggers.sql
-- Author : Iranzi Fidele | ID: 29604
-- Phase 2: BEFORE Row-Level Validation Triggers (R1, R2, R3, R5, R6, R9, R11)
-- ============================================================================

/*
TRIGGER: trg_students_validate
Table  : STUDENTS
Timing : BEFORE    Level: ROW
Events : INSERT OR UPDATE
Rules  : R1
Author : Iranzi Fidele | ID: 29604
*/
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.first_name IS NULL OR :NEW.last_name IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'First and last names are required'
        );
    END IF;

    v_at_pos  := INSTR(NVL(:NEW.email, ''), '@');
    v_dot_pos := CASE
                     WHEN v_at_pos > 0 THEN INSTR(:NEW.email, '.', v_at_pos + 1)
                     ELSE 0
                 END;

    IF v_at_pos = 0 OR v_dot_pos = 0 OR v_dot_pos = LENGTH(:NEW.email) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format: ' || NVL(:NEW.email, '<NULL>')
        );
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status: ' || :NEW.status
        );
    END IF;
END trg_students_validate;
/

/*
TRIGGER: trg_enrollments_before_insert
Table  : ENROLLMENTS
Timing : BEFORE    Level: ROW
Events : INSERT
Rules  : R2, R3, R11
Author : Iranzi Fidele | ID: 29604
*/
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_num_part    VARCHAR2(30);
    v_course_lvl  NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT status, gpa
      INTO v_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    IF v_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_status
        );
    END IF;

    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    v_num_part := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_num_part IS NOT NULL THEN
        v_course_lvl := TO_NUMBER(v_num_part);
        IF v_course_lvl >= 500 AND NVL(v_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Student ' || :NEW.student_id || ' GPA ' ||
                NVL(TO_CHAR(v_gpa, 'FM90.00'), 'NULL') ||
                ' is below 3.0 for course ' || v_course_code
            );
        END IF;
    END IF;
END trg_enrollments_before_insert;
/

/*
TRIGGER: trg_enrollments_score
Table  : ENROLLMENTS
Timing : BEFORE    Level: ROW
Events : INSERT OR UPDATE OF score, grade
Rules  : R5, R6
Author : Iranzi Fidele | ID: 29604
*/
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
DECLARE
    v_rounded NUMBER(5,2);
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, '~~') <> NVL(:OLD.grade, '~~') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Enrollment ' || :NEW.enrollment_id
            );
        END IF;
    END IF;

    IF INSERTING OR UPDATING('SCORE') THEN
        IF :NEW.score IS NULL THEN
            :NEW.grade := NULL;
        ELSE
            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score ' || :NEW.score || ' out of range [0..100]'
                );
            END IF;

            v_rounded  := reg_util_pkg.round_score(:NEW.score);
            :NEW.score := v_rounded;
            :NEW.grade := reg_util_pkg.letter_grade(v_rounded);
        END IF;
    END IF;
END trg_enrollments_score;
/

/*
TRIGGER: trg_courses_protect
Table  : COURSES
Timing : BEFORE    Level: ROW
Events : DELETE OR UPDATE OF max_students
Rules  : R9
Author : Iranzi Fidele | ID: 29604
*/
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_cnt  NUMBER;
    v_active_cnt NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_total_cnt
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_total_cnt > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' has ' || v_total_cnt || ' enrollment(s)'
            );
        END IF;
    END IF;

    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
          INTO v_active_cnt
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status = 'Active';

        IF :NEW.max_students < v_active_cnt THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code || ' has ' || v_active_cnt ||
                ' Active enrollment(s); max_students cannot be ' || :NEW.max_students
            );
        END IF;
    END IF;
END trg_courses_protect;
/
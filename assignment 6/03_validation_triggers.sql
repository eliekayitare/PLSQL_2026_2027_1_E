
--  03_validation_triggers.sql
-- Phase 2: BEFORE row-level validation triggers



CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status: ' || :NEW.status
        );
    END IF;

    IF :NEW.email IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email cannot be NULL'
        );
    END IF;

    v_at_pos  := INSTR(:NEW.email, '@');
    v_dot_pos := INSTR(:NEW.email, '.', v_at_pos + 1);
    IF v_at_pos = 0 OR v_dot_pos = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format: ' || :NEW.email
        );
    END IF;
END;
/

/*
TRIGGER: trg_enrollments_before_insert
Table : ENROLLMENTS
Timing : BEFORE  Level: ROW
Events : INSERT
Rules : R2, R3, R11
Author : IHIMBAZWE Gisele  ID: 28390
*/
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
    v_digits      VARCHAR2(20);
    v_level       NUMBER;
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

    v_digits := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_digits IS NOT NULL THEN
        v_level := TO_NUMBER(v_digits);
        IF v_level >= 500 AND NVL(v_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= 3.0 (student GPA: ' ||
                NVL(TO_CHAR(v_gpa), 'NULL') || ')'
            );
        END IF;
    END IF;
END;
/

/*
TRIGGER: trg_enrollments_score
Table : ENROLLMENTS
Timing : BEFORE  Level: ROW
Events : INSERT OR UPDATE OF score, grade
Rules : R5, R6
Author : IHIMBAZWE Gisele  ID: 28390
*/
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
DECLARE
    v_rounded NUMBER;
BEGIN
    IF UPDATING THEN
        IF UPDATING('GRADE') AND NOT UPDATING('SCORE')
           AND NVL(:NEW.grade, '#') <> NVL(:OLD.grade, '#') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Enrollment ' || :NEW.enrollment_id
            );
        END IF;
    END IF;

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
END;
/

/*
TRIGGER: trg_courses_protect
Table : COURSES
Timing : BEFORE  Level: ROW
Events : DELETE OR UPDATE OF max_students
Rules : R9
Author : IHIMBAZWE Gisele  ID: 28390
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
                'Course ' || :OLD.course_id || ' has ' || v_total_cnt || ' enrollment(s)'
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
                'New max ' || :NEW.max_students || ' < Active enrollments ' || v_active_cnt
            );
        END IF;
    END IF;
END;
/
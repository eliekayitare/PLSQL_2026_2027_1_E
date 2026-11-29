-- File   : 03_validation_triggers.sql
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_email  VARCHAR2(320);
    v_at_pos PLS_INTEGER;
BEGIN
    IF :NEW.first_name IS NOT NULL THEN
        :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    END IF;

    IF :NEW.last_name IS NOT NULL THEN
        :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    END IF;

    IF :NEW.email IS NOT NULL THEN
        v_email := LOWER(TRIM(:NEW.email));
        :NEW.email := v_email;
    ELSE
        v_email := NULL;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status "' || :NEW.status || '"'
        );
    END IF;

    IF v_email IS NULL OR INSTR(v_email, ' ') > 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format "' || NVL(:NEW.email, 'NULL') || '"'
        );
    END IF;

    v_at_pos := INSTR(v_email, '@');
    IF v_at_pos = 0 OR INSTR(v_email, '.', v_at_pos + 1) = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email must contain @ followed by a dot: "' || v_email || '"'
        );
    END IF;
END trg_students_validate;
/
-- TRIGGER : trg_enrollments_before_insert
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status VARCHAR2(20);
    v_gpa            NUMBER(4,2);
    v_course_code    VARCHAR2(20);
    v_course_num_str VARCHAR2(20);
    v_course_num     NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT status, gpa
      INTO v_student_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_student_status
        );
    END IF;

    v_course_num_str := REGEXP_SUBSTR(v_course_code, '[0-9]+$');
    IF v_course_num_str IS NOT NULL THEN
        v_course_num := TO_NUMBER(v_course_num_str);
        IF v_course_num BETWEEN 500 AND 599 AND NVL(v_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= 3.0 (student GPA: ' || NVL(TO_CHAR(v_gpa), 'NULL') || ')'
            );
        END IF;
    END IF;
END trg_enrollments_before_insert;
/
-- TRIGGER : trg_enrollments_score
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
DECLARE
    v_rounded_score NUMBER(5,2);
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Enrollment ' || :NEW.enrollment_id
        );
    END IF;

    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' out of range [0..100]'
            );
        END IF;

        v_rounded_score := reg_util_pkg.round_score(:NEW.score);
        :NEW.score      := v_rounded_score;
        :NEW.grade      := reg_util_pkg.letter_grade(v_rounded_score);
    ELSE
        :NEW.grade := NULL;
    END IF;
END trg_enrollments_score;
/

-- TRIGGER : trg_courses_protect
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enrollments  NUMBER;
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
        SELECT COUNT(*)
          INTO v_active_enrollments
          FROM enrollments
         WHERE course_id = :NEW.course_id
           AND status = 'Active';

        IF :NEW.max_students < v_active_enrollments THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :NEW.course_code || ' has ' || v_active_enrollments ||
                ' active enrollments; cannot set max_students to ' || :NEW.max_students
            );
        END IF;
    END IF;
END trg_courses_protect;
/
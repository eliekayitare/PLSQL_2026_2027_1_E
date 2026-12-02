SET SERVEROUTPUT ON;



CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    :NEW.email := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') = 0
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
       OR :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Check student name, e-mail and status'
        );
    END IF;
END;
/



CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT status, gpa
    INTO v_student_status, v_student_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id
        );
    END IF;

    IF REGEXP_LIKE(UPPER(v_course_code), '^[A-Z]+5[0-9]{2}$')
       AND NVL(v_student_gpa, 0) < 3.0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student ID ' || :NEW.student_id ||
            ' cannot enroll in ' || v_course_code
        );
    END IF;
END;
/



CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Update SCORE instead of GRADE'
        );
    END IF;

    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score
            );
        END IF;

        :NEW.score := reg_util_pkg.round_score(:NEW.score);
    END IF;

    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END;
/


CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ID ' || :OLD.course_id
            );
        END IF;
    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_active_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ID ' || :OLD.course_id ||
                ' has ' || v_active_count || ' Active enrollments'
            );
        END IF;
    END IF;
END;
/

SELECT
    trigger_name,
    table_name,
    triggering_event,
    trigger_type,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY trigger_name;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type = 'TRIGGER'
  AND object_name IN (
      'TRG_STUDENTS_VALIDATE',
      'TRG_ENROLLMENTS_BEFORE_INSERT',
      'TRG_ENROLLMENTS_SCORE',
      'TRG_COURSES_PROTECT'
  )
ORDER BY object_name;

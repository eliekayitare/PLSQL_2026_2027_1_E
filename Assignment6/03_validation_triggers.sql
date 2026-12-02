-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : Normalize and validate student data
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_position PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));
    :NEW.status     := NVL(:NEW.status, 'Active');

    v_at_position := INSTR(:NEW.email, '@');

    IF :NEW.email IS NULL
       OR v_at_position = 0
       OR INSTR(:NEW.email, '.', v_at_position + 1) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email must contain @ followed by a dot'
        );
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Status must be Active, Inactive, Suspended or Graduated'
        );
    END IF;
END;
/
--VERIFICATION
SELECT o.object_name AS trigger_name,
       o.status AS compile_status,
       t.status AS trigger_status
FROM user_objects o
JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE o.object_type = 'TRIGGER'
  AND o.object_name = 'TRG_STUDENTS_VALIDATE';

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : Set enrollment defaults and check student eligibility
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_gpa            students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
    :NEW.status := NVL(:NEW.status, 'Active');

    SELECT status, gpa
    INTO v_student_status, v_gpa
    FROM students
    WHERE student_id = :NEW.student_id;

    SELECT course_code
    INTO v_course_code
    FROM courses
    WHERE course_id = :NEW.course_id;

    IF v_student_status IS NULL OR v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id
        );
    END IF;

    IF REGEXP_LIKE(v_course_code, '5[0-9]{2}$')
       AND (v_gpa IS NULL OR v_gpa < 3.0)
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Course ' || v_course_code
        );
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        -- Let the existing foreign keys handle unknown IDs.
        NULL;
END;
/
--VERIFICATION
SELECT o.object_name AS trigger_name,
       o.status AS compile_status,
       t.status AS trigger_status
FROM user_objects o
JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE o.object_type = 'TRIGGER'
  AND o.object_name = 'TRG_ENROLLMENTS_BEFORE_INSERT';

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : Validate and round scores, then derive the letter grade
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Enrollment ID ' || :OLD.enrollment_id
        );
    END IF;

    IF :NEW.score < 0 OR :NEW.score > 100 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_score,
            'Score entered: ' || :NEW.score
        );
    END IF;

    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END;
/
--VERIFICATION
SELECT o.object_name AS trigger_name,
       o.status AS compile_status,
       t.status AS trigger_status
FROM user_objects o
JOIN user_triggers t ON t.trigger_name = o.object_name
WHERE o.object_type = 'TRIGGER'
  AND o.object_name = 'TRG_ENROLLMENTS_SCORE';

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : Protect courses with existing enrollments
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code
            );
        END IF;

    ELSIF UPDATING THEN
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code || ' has '
                || v_enrollment_count || ' Active enrollments'
            );
        END IF;
    END IF;
END;
/
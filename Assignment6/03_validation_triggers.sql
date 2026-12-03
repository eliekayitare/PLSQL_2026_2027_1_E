-- ============================================================================
-- SCRIPT  : 03_before_triggers.sql
-- PURPOSE : Phase 2 - Row-Level BEFORE Validation Triggers
--           (trg_students_validate, trg_enrollments_before_insert,
--            trg_enrollments_score, trg_courses_protect)
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

SET SERVEROUTPUT ON;

-- ----------------------------------------------------------------------------
-- 2.1 trg_students_validate (BEFORE INSERT OR UPDATE ON STUDENTS - Rule R1)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    -- Normalize names and email
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- Default missing status to 'Active'
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Validate status
    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status "' || :NEW.status || '"'
        );
    END IF;

    -- Validate email: must contain '@' and a '.' after '@'
    IF :NEW.email IS NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email cannot be null'
        );
    END IF;

    v_at_pos  := INSTR(:NEW.email, '@');
    v_dot_pos := INSTR(:NEW.email, '.', v_at_pos + 1);

    IF v_at_pos <= 1 OR v_dot_pos <= v_at_pos + 1 OR v_dot_pos = LENGTH(:NEW.email) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format "' || :NEW.email || '"'
        );
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 2.2 trg_enrollments_before_insert (BEFORE INSERT ON ENROLLMENTS - R2, R3, R11)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_course_num     NUMBER;
BEGIN
    -- Rule R2: Default enrollment_date and status when omitted
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Look up student status and GPA (NO_DATA_FOUND lets FK constraint handle unknown IDs)
    BEGIN
        SELECT status, gpa
          INTO v_student_status, v_student_gpa
          FROM students
         WHERE student_id = :NEW.student_id;

        -- Rule R3: Only Active students may be enrolled
        IF v_student_status <> 'Active' THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_student_not_active,
                'Student ' || :NEW.student_id || ' has status ' || v_student_status
            );
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL; -- Foreign key constraint on student_id will reject unknown students
    END;

    -- Look up course code to check Rule R11 (500-level courses require GPA >= 3.0)
    BEGIN
        SELECT course_code
          INTO v_course_code
          FROM courses
         WHERE course_id = :NEW.course_id;

        -- Extract numeric portion of course_code (e.g. 'CS501' -> 501)
        v_course_num := TO_NUMBER(REGEXP_SUBSTR(v_course_code, '[0-9]+'));

        IF v_course_num >= 500 AND v_course_num < 600 THEN
            IF NVL(v_student_gpa, 0) < 3.0 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_gpa_too_low,
                    v_course_code || ' requires GPA >= 3.0 (student GPA is ' ||
                    NVL(TO_CHAR(v_student_gpa, '0.00'), 'NULL') || ')'
                );
            END IF;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL; -- Foreign key constraint on course_id will reject unknown courses
    END;
END;
/

-- ----------------------------------------------------------------------------
-- 2.3 trg_enrollments_score (BEFORE INSERT OR UPDATE OF score, grade - R5, R6)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- Rule R6: Reject direct grade updates when score is not being updated
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        IF NVL(:NEW.grade, 'X') <> NVL(:OLD.grade, 'X') THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_grade_change,
                'Attempted to change grade from ' || NVL(:OLD.grade, 'NULL') ||
                ' to ' || NVL(:NEW.grade, 'NULL') || ' without updating score'
            );
        END IF;
    END IF;

    -- Rule R5: Validate score range, round to nearest 0.5, and derive letter grade
    IF INSERTING OR UPDATING('SCORE') THEN
        IF :NEW.score IS NULL THEN
            :NEW.grade := NULL;
        ELSE
            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score ' || :NEW.score || ' is outside 0..100'
                );
            END IF;

            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        END IF;
    END IF;
END;
/

-- ----------------------------------------------------------------------------
-- 2.4 trg_courses_protect (BEFORE DELETE OR UPDATE OF max_students - Rule R9)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enr  NUMBER;
    v_active_enr NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_total_enr
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_total_enr > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' still has ' || v_total_enr || ' enrollment(s)'
            );
        END IF;
    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
          INTO v_active_enr
          FROM enrollments
         WHERE course_id = :OLD.course_id
           AND status = 'Active';

        IF :NEW.max_students < v_active_enr THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' currently has ' || v_active_enr ||
                ' Active enrollment(s); cannot set max_students to ' || :NEW.max_students
            );
        END IF;
    END IF;
END;
/

SHOW ERRORS TRIGGER trg_students_validate;
SHOW ERRORS TRIGGER trg_enrollments_before_insert;
SHOW ERRORS TRIGGER trg_enrollments_score;
SHOW ERRORS TRIGGER trg_courses_protect;

-- Verify all 4 triggers are ENABLED and VALID
SELECT trigger_name, table_name, triggering_event, status
  FROM user_triggers
 WHERE trigger_name IN (
     'TRG_STUDENTS_VALIDATE',
     'TRG_ENROLLMENTS_BEFORE_INSERT',
     'TRG_ENROLLMENTS_SCORE',
     'TRG_COURSES_PROTECT'
 )
 ORDER BY trigger_name;
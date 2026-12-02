-- =====================================================================
-- FILE   : 03_validation_triggers.sql
-- PHASE  : 2 - Row-Level Validation Triggers, BEFORE (25 pts)
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Four BEFORE row-level triggers that clean up :NEW values and reject
-- rows that break R1, R2, R3, R5, R6, R9 or R11.  Every error is
-- raised through trg_support_pkg.raise_error with a c_err_* constant.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- =====================================================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1 (names in proper case, email lower-case with '@' and '.',
--               status in ('Active','Inactive','Suspended','Graduated'),
--               default status 'Active')
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_students_validate
    BEFORE INSERT OR UPDATE ON students
    FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    -- 1. Clean names (TRIM + INITCAP)
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- 2. Clean e-mail (TRIM + LOWER)
    :NEW.email := LOWER(TRIM(:NEW.email));

    -- 3. Default status to 'Active' when none supplied
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- 4. Reject an invalid status
    IF :NEW.status NOT IN ('Active','Inactive','Suspended','Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'status ' || :NEW.status || ' is not allowed');
    END IF;

    -- 5. Reject an e-mail missing '@' or missing a '.' after the '@'
    v_at_pos  := INSTR(:NEW.email, '@');
    v_dot_pos := INSTR(:NEW.email, '.', v_at_pos + 1);
    IF :NEW.email IS NULL
       OR v_at_pos  = 0
       OR v_dot_pos = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'bad e-mail ' || :NEW.email);
    END IF;
END;
/
SHOW ERRORS

-- =====================================================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2 (default date & status), R3 (student must be Active),
--           R11 (500-level course requires GPA >= 3.0)
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
    BEFORE INSERT ON enrollments
    FOR EACH ROW
DECLARE
    v_s_status  students.status%TYPE;
    v_s_gpa     students.gpa%TYPE;
    v_c_code    courses.course_code%TYPE;
BEGIN
    -- R2 : defaults for a missing date and status
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- R3 : student must exist (FK) and be Active
    SELECT status, NVL(gpa, 0)
    INTO   v_s_status, v_s_gpa
    FROM   students
    WHERE  student_id = :NEW.student_id;

    IF v_s_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'student ' || :NEW.student_id || ' is ' || v_s_status);
    END IF;

    -- R11 : 500-level courses require GPA >= 3.0
    SELECT course_code
    INTO   v_c_code
    FROM   courses
    WHERE  course_id = :NEW.course_id;

    IF REGEXP_LIKE(v_c_code, '[A-Z]+5[0-9]{2}$')
       AND v_s_gpa < 3.0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'student ' || :NEW.student_id || ' (GPA ' || v_s_gpa
            || ') into ' || v_c_code);
    END IF;
END;
/
SHOW ERRORS

-- =====================================================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5 (score 0-100, round to nearest 0.5, grade derived),
--           R6 (grade cannot be changed without changing the score)
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
    BEFORE INSERT OR UPDATE OF score, grade ON enrollments
    FOR EACH ROW
BEGIN
    -- R6 : grade-only change is forbidden (only applies to UPDATE)
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'grade changed without a new score');
    END IF;

    -- R5 : score range + rounding + derived grade
    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'score ' || :NEW.score || ' is outside 0..100');
        END IF;
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    ELSE
        -- NULL score -> NULL grade
        :NEW.grade := NULL;
    END IF;
END;
/
SHOW ERRORS

-- =====================================================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9 (course with enrollments cannot be deleted; new
--               max_students may not drop below current Active count)
-- =====================================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
    BEFORE DELETE OR UPDATE OF max_students ON courses
    FOR EACH ROW
DECLARE
    v_any_enr    NUMBER;
    v_active_enr NUMBER;
BEGIN
    IF DELETING THEN
        -- Any enrollment (any status) blocks the delete
        SELECT COUNT(*) INTO v_any_enr
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_any_enr > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' has ' || v_any_enr || ' enrollment(s)');
        END IF;

    ELSIF UPDATING THEN
        -- New max_students must be >= current Active enrollments
        SELECT COUNT(*) INTO v_active_enr
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = 'Active';

        IF :NEW.max_students < v_active_enr THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_active_enr
                || ' Active, cannot drop max_students to ' || :NEW.max_students);
        END IF;
    END IF;
END;
/
SHOW ERRORS

PROMPT ==========================================================
PROMPT  Phase 2 complete.  Status of the four triggers:
PROMPT ==========================================================
COLUMN trigger_name FORMAT A32
COLUMN table_name   FORMAT A14
COLUMN status       FORMAT A10
COLUMN trigger_type FORMAT A20

SELECT trigger_name, table_name, trigger_type, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE',
                        'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE',
                        'TRG_COURSES_PROTECT')
ORDER  BY trigger_name;
